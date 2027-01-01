// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/session.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QProcess>
#include <QStandardPaths>

#include "absl/log/log.h"

#include "src/dock/dock_window.h"

namespace dock {
namespace {

constexpr char kCookieVariable[] = "DDE_SESSION_PROCESS_COOKIE_ID";

}  // namespace

QString TakeSessionCookie() {
  const QString cookie = qEnvironmentVariable(kCookieVariable);
  qunsetenv(kCookieVariable);
  return cookie;
}

void RegisterSession(const QString& cookie, bool wait) {
  if (cookie.isEmpty()) {
    return;
  }
  QDBusMessage call = QDBusMessage::createMethodCall(
    QStringLiteral("com.deepin.SessionManager"),
    QStringLiteral("/com/deepin/SessionManager"),
    QStringLiteral("com.deepin.SessionManager"),
    QStringLiteral("Register"));
  call << cookie;
  if (wait) {
    QDBusConnection::sessionBus().call(call, QDBus::Block, 3000);
    return;
  }
  auto* watcher = new QDBusPendingCallWatcher(
    QDBusConnection::sessionBus().asyncCall(call), qApp);
  QObject::connect(watcher, &QDBusPendingCallWatcher::finished, watcher,
    [watcher] {
      const QDBusPendingReply<bool> reply = *watcher;
      if (reply.isError()) {
        LOG(ERROR) << "Failed to register with the session manager: "
          << reply.error().message().toStdString();
      } else if (!reply.value()) {
        LOG(WARNING) << "The session manager did not accept the dock.";
      }
      watcher->deleteLater();
    });
}

void StartSniServer() {
  const QString server =
    QStandardPaths::findExecutable(QStringLiteral("gxde-sni-server"));
  if (server.isEmpty()) {
    LOG(WARNING) << "gxde-sni-server is not installed: without another "
      "StatusNotifierWatcher there are no tray icons.";
    return;
  }
  if (!QProcess::startDetached(server, {})) {
    LOG(ERROR) << "Failed to start " << server.toStdString() << ".";
  }
}

DockAdaptor::DockAdaptor(DockWindow* window)
    : QDBusAbstractAdaptor(window), window_(window) {
  connect(window, &DockWindow::PanelGeometryChanged, this,
    [this] { emit geometryChanged(Geometry()); });
}

QRect DockAdaptor::Geometry() const {
  return window_->PanelGeometry();
}

void DockAdaptor::Publish(DockWindow* window) {
  new DockAdaptor(window);
  QDBusConnection bus = QDBusConnection::sessionBus();
  if (!bus.registerObject(QStringLiteral("/com/deepin/dde/Dock"), window,
                          QDBusConnection::ExportAdaptors)
      || !bus.registerService(QStringLiteral("com.deepin.dde.Dock"))) {
    LOG(ERROR) << "Failed to publish com.deepin.dde.Dock: "
      << bus.lastError().message().toStdString();
  }
}

}  // namespace dock
