// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_DOCK_ACTIONS_H_
#define SRC_DOCK_DOCK_ACTIONS_H_

#include <QObject>

namespace dock {

/// One-shot desktop actions behind the dock's fixed items.
class DockActions : public QObject {
  Q_OBJECT

 public:
  // Whether more than one user can log in, so that the shutdown menu
  // offers to switch between them.
  Q_PROPERTY(bool multipleUsers READ multipleUsers NOTIFY multipleUsersChanged)

 public:
  explicit DockActions(QObject* parent = nullptr);

  bool multipleUsers() const { return multiple_users_; }

  /// Shows or hides the GXDE launcher.
  Q_INVOKABLE void toggleLauncher();
  /// Minimizes every window, or brings them back.
  Q_INVOKABLE void toggleDesktop();
  /// Opens the notification center.
  Q_INVOKABLE void showNotifications();
  /// Opens the control center.
  Q_INVOKABLE void showControlCenter();
  /// Opens one page of the control center, such as "sound" or "network".
  Q_INVOKABLE void showControlCenterModule(const QString& module);
  /// Brings up the calendar.
  Q_INVOKABLE void showCalendar();

  /// Whether a program is installed, on the PATH.
  Q_INVOKABLE bool hasProgram(const QString& name) const;
  /// Starts a program on its own.
  Q_INVOKABLE void launch(const QString& program,
                          const QStringList& arguments = {});
  /// Whether the system has swap, which hibernating needs.
  Q_INVOKABLE bool hasSwap() const;
  /// Reads again how many users there are.
  Q_INVOKABLE void refreshUsers();

  /// Shows the shutdown screen.
  Q_INVOKABLE void showShutdown();
  /// Does one of the shutdown screen's actions: "Shutdown", "Restart",
  /// "Suspend", "Hibernate", "Logout" or "SwitchUser".
  Q_INVOKABLE void shutdownAction(const QString& action);
  /// Locks the screen.
  Q_INVOKABLE void lockScreen();

  /// Whether the on-screen keyboard is Kylin's, on Fcitx 5, rather than
  /// Onboard: where it is installed it is the one the original dock shows.
  Q_INVOKABLE bool fcitxKeyboard() const;
  /// Shows or hides the on-screen keyboard.
  Q_INVOKABLE void toggleOnboard();
  /// Shows or hides the grand search window.
  Q_INVOKABLE void toggleGrandSearch();
  /// Opens the grand search settings.
  Q_INVOKABLE void showGrandSearchSettings();
  /// Shows or hides the system monitor's popup.
  Q_INVOKABLE void toggleSystemMonitorPopup();
  /// Brings up the system monitor, starting it if needed.
  Q_INVOKABLE void openSystemMonitor();
  /// The system monitor the dock menu starts: GXDE's, or deepin's. Empty
  /// when neither is installed.
  Q_INVOKABLE QString systemMonitorProgram() const;
  /// Starts it, on X11 as the DTK app it is.
  Q_INVOKABLE void startSystemMonitor();

 signals:
  void multipleUsersChanged();

 private:
  bool multiple_users_ = false;
};

}  // namespace dock

#endif  // SRC_DOCK_DOCK_ACTIONS_H_
