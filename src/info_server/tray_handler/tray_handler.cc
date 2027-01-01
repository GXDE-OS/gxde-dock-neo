/*
 * Copyright (C) 2027 CharOfString <root@charofstring.cc>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QStringList>
#include <QDBusInterface>

#include "absl/log/log.h"
#include "absl/log/check.h"
#include "absl/strings/str_format.h"
#include "absl/strings/str_cat.h"

#include "src/info_server/tray_handler/tray_handler.h"
#include "src/utils/dbus_def.h"

namespace panel {
namespace backend {

TrayHandler::TrayHandler() {
  LOG(INFO) << absl::StrCat("Connecting status notifier as host...");
  host_service_ = "org.freedesktop.StatusNotifierHost-" +
    QString::number(QCoreApplication::applicationPid());
  QDBusConnection::sessionBus().registerService(host_service_);

  QDBusConnection::sessionBus().connect(DBUS_STATUS_NOTIFIER_WATCHER_SERVICE,
    DBUS_STATUS_NOTIFIER_WATCHER_PATH, DBUS_STATUS_NOTIFIER_WATCHER_INTERFACE,
    DBUS_STATUS_NOTIFIER_WATCHER_ICON_REGISTERED_METHOD, this,
    SLOT(OnTrayIconRegistered(QString)));

  QDBusConnection::sessionBus().connect(DBUS_STATUS_NOTIFIER_WATCHER_SERVICE,
    DBUS_STATUS_NOTIFIER_WATCHER_PATH, DBUS_STATUS_NOTIFIER_WATCHER_INTERFACE,
    DBUS_STATUS_NOTIFIER_WATCHER_ICON_UNREGISTERED_METHOD, this,
    SLOT(OnTrayIconUnregistered(QString)));
}

TrayHandler::~TrayHandler() {
  LOG(INFO) << absl::StrCat("TrayHandler is being deleted.");
}

void TrayHandler::InitDataServer() {
  LOG(INFO) << absl::StrCat("Initializing QDBusServiceWatcher...");
  if (service_watcher_ == nullptr) {
    service_watcher_ = new QDBusServiceWatcher(this);
  }
  service_watcher_->setConnection(QDBusConnection::sessionBus());
  service_watcher_->setWatchMode(QDBusServiceWatcher::WatchForOwnerChange);
  QObject::connect(service_watcher_, &QDBusServiceWatcher::serviceOwnerChanged,
    this, [this](const QString &service, const QString &old,
        const QString &newOwner){
      if (newOwner.isEmpty()) {
        OnTrayIconUnregistered(service);
      }
    });

  auto* watcher_watcher = new QDBusServiceWatcher(
    DBUS_STATUS_NOTIFIER_WATCHER_SERVICE, QDBusConnection::sessionBus(),
    QDBusServiceWatcher::WatchForRegistration, this);
  QObject::connect(watcher_watcher, &QDBusServiceWatcher::serviceRegistered,
    this, &TrayHandler::ConnectToWatcher);

  if (QDBusConnection::sessionBus().interface()->isServiceRegistered(
      DBUS_STATUS_NOTIFIER_WATCHER_SERVICE)) {
    ConnectToWatcher();
  } else {
    LOG(INFO) << "No StatusNotifierWatcher yet, waiting for one.";
  }
}

void TrayHandler::ConnectToWatcher() {
  QDBusMessage call_host = QDBusMessage::createMethodCall(
    DBUS_STATUS_NOTIFIER_WATCHER_SERVICE, DBUS_STATUS_NOTIFIER_WATCHER_PATH,
    DBUS_STATUS_NOTIFIER_WATCHER_INTERFACE,
    DBUS_STATUS_NOTIFIER_WATCHER_METHOD);
  call_host << host_service_;
  QDBusConnection::sessionBus().asyncCall(call_host);

  QDBusMessage call_items = QDBusMessage::createMethodCall(
    DBUS_STATUS_NOTIFIER_WATCHER_SERVICE, DBUS_STATUS_NOTIFIER_WATCHER_PATH,
    "org.freedesktop.DBus.Properties", "Get");
  call_items << QString(DBUS_STATUS_NOTIFIER_WATCHER_INTERFACE)
    << QString(DBUS_STATUS_NOTIFIER_WATCHER_GET_REGISTERED_METHOD);
  auto* pending = new QDBusPendingCallWatcher(
    QDBusConnection::sessionBus().asyncCall(call_items), this);
  QObject::connect(pending, &QDBusPendingCallWatcher::finished, this,
    [this, pending] {
      const QDBusPendingReply<QDBusVariant> reply = *pending;
      pending->deleteLater();
      if (reply.isError()) {
        LOG(ERROR) << absl::StrCat(
          "Failed to read RegisteredStatusNotifierItems property: ",
          reply.error().message().toStdString());
        return;
      }
      const QStringList services = reply.value().variant().toStringList();
      LOG(INFO) << absl::StrFormat("Found %d existing icons.",
        services.count());
      for (const QString& service : services) {
        OnTrayIconRegistered(service);
      }
    });
}

void TrayHandler::OnTrayIconRegistered(const QString& service) {
  service_watcher_->addWatchedService(service);
  LOG(INFO) << absl::StrCat("Emitting service append: ",
    service.toStdString());
  emit NewTrayIcon(service);
}

void TrayHandler::OnTrayIconUnregistered(const QString& service) {
  emit TrayIconDeleted(service);
}

}  // namespace backend
}  // namespace panel
