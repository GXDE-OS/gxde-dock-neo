// SPDX-License-Identifier: GPL-3.0-or-later

#ifndef SRC_DOCK_DOCK_ACTIONS_H_
#define SRC_DOCK_DOCK_ACTIONS_H_

#include <QObject>

namespace dock {

/// One-shot desktop actions behind the dock's fixed items.
class DockActions : public QObject {
  Q_OBJECT

 public:
  using QObject::QObject;

  /// Shows or hides the GXDE launcher.
  Q_INVOKABLE void toggleLauncher();
  /// Minimizes every window, or brings them back.
  Q_INVOKABLE void toggleDesktop();
  /// Opens the notification center.
  Q_INVOKABLE void showNotifications();
};

}  // namespace dock

#endif  // SRC_DOCK_DOCK_ACTIONS_H_
