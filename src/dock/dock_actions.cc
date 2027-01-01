// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/dock_actions.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>

#include <functional>

#include "absl/log/log.h"

namespace dock {
namespace {

constexpr char kDesktopToggle[] = "/usr/lib/deepin-daemon/desktop-toggle";

void CallSessionMethod(const QString& service, const QString& path,
    const QString& interface, const QString& method,
    const QVariantList& arguments = {}) {
  QDBusMessage message =
    QDBusMessage::createMethodCall(service, path, interface, method);
  message.setArguments(arguments);
  QDBusConnection::sessionBus().asyncCall(message);
}

// Calls a method, and runs `then` with the reply, or `failed` when the call
// fails.
void CallThen(const QDBusConnection& bus, const QDBusMessage& message,
    QObject* context, std::function<void(const QDBusMessage&)> then,
    std::function<void()> failed = {}) {
  auto* watcher = new QDBusPendingCallWatcher(bus.asyncCall(message), context);
  QObject::connect(watcher, &QDBusPendingCallWatcher::finished, context,
    [watcher, then, failed] {
      watcher->deleteLater();
      const QDBusMessage reply = watcher->reply();
      if (reply.type() == QDBusMessage::ReplyMessage) {
        if (then) then(reply);
      } else {
        LOG(WARNING) << "D-Bus call failed: "
                     << reply.errorMessage().toStdString();
        if (failed) failed();
      }
    });
}

QDBusMessage Method(const QString& service, const QString& path,
    const QString& interface, const QString& method,
    const QVariantList& arguments = {}) {
  QDBusMessage message =
    QDBusMessage::createMethodCall(service, path, interface, method);
  message.setArguments(arguments);
  return message;
}

void CallControlCenter(const QString& method,
    const QVariantList& arguments = {}) {
  CallSessionMethod(QStringLiteral("com.deepin.dde.ControlCenter"),
    QStringLiteral("/com/deepin/dde/ControlCenter"),
    QStringLiteral("com.deepin.dde.ControlCenter"), method, arguments);
}

}  // namespace

DockActions::DockActions(QObject* parent) : QObject(parent) {
  refreshUsers();
}

void DockActions::toggleLauncher() {
  CallSessionMethod(QStringLiteral("com.deepin.dde.Launcher"),
    QStringLiteral("/com/deepin/dde/Launcher"),
    QStringLiteral("com.deepin.dde.Launcher"), QStringLiteral("Toggle"));
}

void DockActions::toggleDesktop() {
  if (!QFileInfo::exists(QLatin1String(kDesktopToggle))) {
    LOG(WARNING) << kDesktopToggle << " is missing, cannot show the desktop.";
    return;
  }
  QProcess::startDetached(QLatin1String(kDesktopToggle), {});
}

void DockActions::showNotifications() {
  CallControlCenter(QStringLiteral("ShowNotify"));
}

void DockActions::showControlCenter() {
  CallControlCenter(QStringLiteral("Show"));
}

void DockActions::showControlCenterModule(const QString& module) {
  CallControlCenter(QStringLiteral("ShowModule"), {module});
}

void DockActions::showCalendar() {
  CallSessionMethod(QStringLiteral("com.deepin.Calendar"),
    QStringLiteral("/com/deepin/Calendar"),
    QStringLiteral("com.deepin.Calendar"), QStringLiteral("RaiseWindow"));
}

bool DockActions::hasProgram(const QString& name) const {
  return !QStandardPaths::findExecutable(name).isEmpty();
}

void DockActions::launch(const QString& program,
    const QStringList& arguments) {
  if (!QProcess::startDetached(program, arguments)) {
    LOG(WARNING) << "Could not start " << program.toStdString();
  }
}

QString DockActions::systemMonitorProgram() const {
  for (const char* program : {"/usr/bin/gxde-system-monitor",
                              "/usr/bin/deepin-system-monitor"}) {
    if (QFile::exists(QLatin1String(program))) {
      return QLatin1String(program);
    }
  }
  return {};
}

void DockActions::startSystemMonitor() {
  const QString program = systemMonitorProgram();
  if (program.isEmpty()) {
    return;
  }
  QProcess process;
  QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
  env.insert(QStringLiteral("QT_QPA_PLATFORM"), QStringLiteral("dxcb;xcb"));
  env.insert(QStringLiteral("QT_QPA_PLATFORMTHEME"), QStringLiteral("deepin"));
  process.setProcessEnvironment(env);
  process.setProgram(program);
  if (!process.startDetached()) {
    LOG(WARNING) << "Could not start " << program.toStdString();
  }
}

bool DockActions::hasSwap() const {
  // The first line of the list is its header.
  QFile swaps(QStringLiteral("/proc/swaps"));
  if (!swaps.open(QIODevice::ReadOnly | QIODevice::Text)) return false;
  return swaps.readAll().trimmed().count('\n') > 0;
}

void DockActions::refreshUsers() {
  auto apply = [this](int count) {
    const bool multiple = count > 1;
    if (multiple == multiple_users_) return;
    multiple_users_ = multiple;
    emit multipleUsersChanged();
  };
  // The deepin accounts service, else the freedesktop one.
  CallThen(QDBusConnection::systemBus(),
    Method(QStringLiteral("com.deepin.daemon.Accounts"),
      QStringLiteral("/com/deepin/daemon/Accounts"),
      QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"),
      {QStringLiteral("com.deepin.daemon.Accounts"), QStringLiteral("UserList")}),
    this,
    [apply](const QDBusMessage& reply) {
      apply(reply.arguments().value(0).value<QDBusVariant>().variant()
              .toStringList().size());
    },
    [this, apply] {
      CallThen(QDBusConnection::systemBus(),
        Method(QStringLiteral("org.freedesktop.Accounts"),
          QStringLiteral("/org/freedesktop/Accounts"),
          QStringLiteral("org.freedesktop.Accounts"),
          QStringLiteral("ListCachedUsers")),
        this, [apply](const QDBusMessage& reply) {
          apply(qdbus_cast<QList<QDBusObjectPath>>(reply.arguments().value(0))
                  .size());
        });
    });
}

void DockActions::showShutdown() {
  shutdownAction(QStringLiteral("Show"));
}

void DockActions::shutdownAction(const QString& action) {
  CallSessionMethod(QStringLiteral("com.deepin.dde.shutdownFront"),
    QStringLiteral("/com/deepin/dde/shutdownFront"),
    QStringLiteral("com.deepin.dde.shutdownFront"), action);
}

void DockActions::lockScreen() {
  CallSessionMethod(QStringLiteral("com.deepin.dde.lockFront"),
    QStringLiteral("/com/deepin/dde/lockFront"),
    QStringLiteral("com.deepin.dde.lockFront"), QStringLiteral("Show"));
}

bool DockActions::fcitxKeyboard() const {
  return hasProgram(QStringLiteral("kylin-virtual-keyboard"));
}

void DockActions::toggleOnboard() {
  if (fcitxKeyboard()) {
    CallSessionMethod(QStringLiteral("org.fcitx.Fcitx5"),
      QStringLiteral("/virtualkeyboard"),
      QStringLiteral("org.fcitx.Fcitx.VirtualKeyboard1"),
      QStringLiteral("ToggleVirtualKeyboard"));
    return;
  }
  // The keyboard's service starts it when it is not running.
  CallSessionMethod(QStringLiteral("org.onboard.Onboard"),
    QStringLiteral("/org/onboard/Onboard/Keyboard"),
    QStringLiteral("org.onboard.Onboard.Keyboard"),
    QStringLiteral("ToggleVisible"));
}

void DockActions::toggleGrandSearch() {
  const QString service = QStringLiteral("com.deepin.dde.GrandSearch");
  const QString path = QStringLiteral("/com/deepin/dde/GrandSearch");
  CallThen(QDBusConnection::sessionBus(),
    Method(service, path, service, QStringLiteral("IsVisible")), this,
    [service, path](const QDBusMessage& reply) {
      const bool visible = reply.arguments().value(0).toBool();
      CallSessionMethod(service, path, service, QStringLiteral("SetVisible"),
                        {!visible});
    });
}

void DockActions::showGrandSearchSettings() {
  CallSessionMethod(QStringLiteral("com.deepin.dde.GrandSearchSetting"),
    QStringLiteral("/com/deepin/dde/GrandSearchSetting"),
    QStringLiteral("com.deepin.dde.GrandSearchSetting"),
    QStringLiteral("Show"));
}

void DockActions::toggleSystemMonitorPopup() {
  CallSessionMethod(QStringLiteral("com.deepin.SystemMonitorPluginPopup"),
    QStringLiteral("/com/deepin/SystemMonitorPluginPopup"),
    QStringLiteral("com.deepin.SystemMonitorPluginPopup"),
    QStringLiteral("slotShowOrHideSystemMonitorPluginPopupWidget"));
}

void DockActions::openSystemMonitor() {
  // A running monitor is raised; otherwise it is started.
  CallThen(QDBusConnection::sessionBus(),
    Method(QStringLiteral("com.deepin.SystemMonitorMain"),
      QStringLiteral("/com/deepin/SystemMonitorMain"),
      QStringLiteral("com.deepin.SystemMonitorMain"),
      QStringLiteral("slotRaiseWindow")),
    this, nullptr,
    [this] { launch(QStringLiteral("deepin-system-monitor")); });
}

}  // namespace dock
