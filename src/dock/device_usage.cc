// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/device_usage.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDir>
#include <QFile>
#include <QRegularExpression>

namespace dock {
namespace {

const QString kService = QStringLiteral("com.gxde.daemon.devicemonitor");
const QString kPath = QStringLiteral("/com/gxde/daemon/devicemonitor");
const QString kInterface = QStringLiteral("com.gxde.daemon.devicemonitor");

// Sound servers hold the microphone for the programs that record through
// them, so they are not named as its users.
const QStringList kSoundServers = {
  QStringLiteral("pipewire"), QStringLiteral("pipewire-pulse"),
  QStringLiteral("pulseaudio"), QStringLiteral("wireplumber"),
};

QStringList Named(QStringList users) {
  for (const QString& server : kSoundServers) users.removeAll(server);
  users.removeDuplicates();
  return users;
}

}  // namespace

DeviceUsage::DeviceUsage(QObject* parent) : QObject(parent) {
  scan_timer_.setInterval(2000);
  connect(&scan_timer_, &QTimer::timeout, this, &DeviceUsage::ScanProcesses);
}

void DeviceUsage::setActive(bool active) {
  if (active == active_) return;
  active_ = active;
  QDBusConnection bus = QDBusConnection::systemBus();
  if (active) {
    connected_ = bus.connect(kService, kPath, kInterface,
      QStringLiteral("UsageChanged"), this,
      SLOT(OnUsageChanged(bool, bool, QStringList, QStringList)));
    bus.connect(QStringLiteral("org.freedesktop.DBus"),
      QStringLiteral("/org/freedesktop/DBus"),
      QStringLiteral("org.freedesktop.DBus"), QStringLiteral("NameOwnerChanged"),
      this, SLOT(OnOwnerChanged(QString, QString, QString)));
    AskService();
  } else {
    bus.disconnect(kService, kPath, kInterface, QStringLiteral("UsageChanged"),
      this, SLOT(OnUsageChanged(bool, bool, QStringList, QStringList)));
    bus.disconnect(QStringLiteral("org.freedesktop.DBus"),
      QStringLiteral("/org/freedesktop/DBus"),
      QStringLiteral("org.freedesktop.DBus"), QStringLiteral("NameOwnerChanged"),
      this, SLOT(OnOwnerChanged(QString, QString, QString)));
    scan_timer_.stop();
    Apply(false, false, {}, {});
  }
  emit activeChanged();
}

void DeviceUsage::AskService() {
  const QDBusMessage message = QDBusMessage::createMethodCall(
    kService, kPath, kInterface, QStringLiteral("GetUsage"));
  auto* watcher = new QDBusPendingCallWatcher(
    QDBusConnection::systemBus().asyncCall(message), this);
  connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
    watcher->deleteLater();
    if (!active_) return;
    QDBusPendingReply<bool, bool, QStringList, QStringList> reply = *watcher;
    if (reply.isError()) {
      // No service: look for ourselves.
      ScanProcesses();
      scan_timer_.start();
      return;
    }
    scan_timer_.stop();
    Apply(reply.argumentAt<0>(), reply.argumentAt<1>(), reply.argumentAt<2>(),
          reply.argumentAt<3>());
  });
}

void DeviceUsage::OnUsageChanged(bool camera, bool microphone,
    const QStringList& camera_users, const QStringList& microphone_users) {
  if (!active_) return;
  scan_timer_.stop();
  Apply(camera, microphone, camera_users, microphone_users);
}

void DeviceUsage::OnOwnerChanged(const QString& name, const QString&,
    const QString&) {
  if (active_ && name == kService) AskService();
}

void DeviceUsage::ScanProcesses() {
  // Programs holding a video device, or a sound card's capture device.
  static const QRegularExpression camera(QStringLiteral("^/dev/video\\d+$"));
  static const QRegularExpression microphone(
    QStringLiteral("^/dev/snd/pcmC\\d+D\\d+c$"));
  bool camera_in_use = false;
  bool microphone_in_use = false;
  QStringList camera_users;
  QStringList microphone_users;
  const QDir proc(QStringLiteral("/proc"));
  for (const QString& pid : proc.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
    if (!pid.front().isDigit()) continue;
    const QDir fds(proc.filePath(pid) + QStringLiteral("/fd"));
    bool uses_camera = false;
    bool uses_microphone = false;
    for (const QString& fd : fds.entryList(QDir::System | QDir::NoDotAndDotDot)) {
      const QString target = QFile::symLinkTarget(fds.filePath(fd));
      if (!target.startsWith(QLatin1String("/dev/"))) continue;
      uses_camera = uses_camera || camera.match(target).hasMatch();
      uses_microphone = uses_microphone || microphone.match(target).hasMatch();
    }
    if (!uses_camera && !uses_microphone) continue;
    QFile comm(proc.filePath(pid) + QStringLiteral("/comm"));
    const QString name = comm.open(QIODevice::ReadOnly)
      ? QString::fromUtf8(comm.readAll()).trimmed() : QString();
    if (uses_camera) {
      camera_in_use = true;
      if (!name.isEmpty()) camera_users << name;
    }
    if (uses_microphone) {
      microphone_in_use = true;
      if (!name.isEmpty()) microphone_users << name;
    }
  }
  Apply(camera_in_use, microphone_in_use, camera_users, microphone_users);
}

void DeviceUsage::Apply(bool camera, bool microphone, QStringList camera_users,
    QStringList microphone_users) {
  camera_users = Named(camera_users);
  microphone_users = Named(microphone_users);
  if (camera == camera_in_use_ && microphone == microphone_in_use_
      && camera_users == camera_users_ && microphone_users == microphone_users_) {
    return;
  }
  camera_in_use_ = camera;
  microphone_in_use_ = microphone;
  camera_users_ = camera_users;
  microphone_users_ = microphone_users;
  emit changed();
}

}  // namespace dock
