// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_SESSION_H_
#define SRC_DOCK_SESSION_H_

#include <QDBusAbstractAdaptor>
#include <QRect>
#include <QString>

namespace dock {

class DockWindow;

/// Takes the cookie startdde gave the dock out of the environment, so that
/// nothing the dock starts inherits it. Empty when startdde did not start it.
QString TakeSessionCookie();

/// Tells startdde the dock is up. Until then it holds back the desktop and
/// the autostart programs, for up to 30 seconds. With @p wait it returns only
/// once that is done, for a dock about to quit without an event loop.
void RegisterSession(const QString& cookie, bool wait = false);

/// Starts the StatusNotifierWatcher the tray icons register with. It quits by
/// itself when there is one already.
void StartSniServer();

/// com.deepin.dde.Dock, the original dock's interface: startdde's watchdog
/// looks for the name, and other parts of the desktop for the geometry.
class DockAdaptor : public QDBusAbstractAdaptor {
  Q_OBJECT
  Q_CLASSINFO("D-Bus Interface", "com.deepin.dde.Dock")
  Q_PROPERTY(QRect geometry READ Geometry NOTIFY geometryChanged)

 public:
  explicit DockAdaptor(DockWindow* window);

  QRect Geometry() const;

  /// Puts @p window on the session bus.
  static void Publish(DockWindow* window);

 signals:
  void geometryChanged(QRect geometry);

 private:
  DockWindow* window_;
};

}  // namespace dock

#endif  // SRC_DOCK_SESSION_H_
