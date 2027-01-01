// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/smart_hide.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>

namespace dock {
namespace {

constexpr char kService[] = "top.gxde.daemon.dock";
constexpr char kPath[] = "/top/gxde/daemon/dock";
constexpr char kProperties[] = "org.freedesktop.DBus.Properties";

// The daemon's HideState.
constexpr int kStateHide = 2;

}  // namespace

SmartHide::SmartHide(QObject* parent)
    : QObject(parent),
      service_(QLatin1String(kService)),
      path_(QLatin1String(kPath)) {
  QDBusConnection::sessionBus().connect(service_, path_,
    QLatin1String(kProperties), QStringLiteral("PropertiesChanged"), this,
    SLOT(OnPropertiesChanged(QString, QVariantMap, QStringList)));
}

void SmartHide::SetActive(bool active) {
  if (active == active_) {
    return;
  }
  active_ = active;
  emit ActiveChanged();
  if (active_) {
    SendRect();
    ReadHideState();
  } else {
    SetHide(false);
  }
}

void SmartHide::setDockRect(const QRect& rect, qreal ratio) {
  const QRect device(qRound(rect.x() * ratio), qRound(rect.y() * ratio),
    qRound(rect.width() * ratio), qRound(rect.height() * ratio));
  if (device == device_rect_) {
    return;
  }
  device_rect_ = device;
  SendRect();
}

void SmartHide::SendRect() {
  if (!active_ || device_rect_.isEmpty()) {
    return;
  }
  QDBusMessage message = QDBusMessage::createMethodCall(service_, path_,
    service_, QStringLiteral("SetFrontendWindowRect"));
  message << device_rect_.x() << device_rect_.y()
          << static_cast<uint>(device_rect_.width())
          << static_cast<uint>(device_rect_.height());
  QDBusConnection::sessionBus().asyncCall(message);
}

void SmartHide::ReadHideState() {
  QDBusMessage message = QDBusMessage::createMethodCall(service_, path_,
    QLatin1String(kProperties), QStringLiteral("Get"));
  message << service_ << QStringLiteral("HideState");
  auto* watcher = new QDBusPendingCallWatcher(
    QDBusConnection::sessionBus().asyncCall(message), this);
  connect(watcher, &QDBusPendingCallWatcher::finished, this,
    [this](QDBusPendingCallWatcher* call) {
      call->deleteLater();
      const QDBusPendingReply<QDBusVariant> reply = *call;
      if (!reply.isError() && active_) {
        SetHide(reply.value().variant().toInt() == kStateHide);
      }
    });
}

void SmartHide::OnPropertiesChanged(const QString& interface,
    const QVariantMap& changed, const QStringList&) {
  if (!active_ || interface != service_) {
    return;
  }
  const auto it = changed.constFind(QStringLiteral("HideState"));
  if (it != changed.constEnd()) {
    SetHide(it->toInt() == kStateHide);
  }
}

void SmartHide::SetHide(bool hide) {
  if (hide != hide_) {
    hide_ = hide;
    emit HideChanged();
  }
}

}  // namespace dock
