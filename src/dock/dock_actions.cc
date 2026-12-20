// SPDX-License-Identifier: GPL-3.0-or-later

#include "src/dock/dock_actions.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QFileInfo>
#include <QProcess>

#include "absl/log/log.h"

namespace dock {
namespace {

constexpr char kDesktopToggle[] = "/usr/lib/deepin-daemon/desktop-toggle";

void CallSessionMethod(const QString& service, const QString& path,
    const QString& interface, const QString& method) {
  QDBusMessage message =
    QDBusMessage::createMethodCall(service, path, interface, method);
  QDBusConnection::sessionBus().asyncCall(message);
}

}  // namespace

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
  CallSessionMethod(QStringLiteral("com.deepin.dde.ControlCenter"),
    QStringLiteral("/com/deepin/dde/ControlCenter"),
    QStringLiteral("com.deepin.dde.ControlCenter"),
    QStringLiteral("ShowNotify"));
}

}  // namespace dock
