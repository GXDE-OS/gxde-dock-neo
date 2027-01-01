// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_WINDOW_TRACKER_XCB_WINDOW_TRACKER_H_
#define SRC_DOCK_WINDOW_TRACKER_XCB_WINDOW_TRACKER_H_

#include <xcb/xcb.h>

#include <QAbstractNativeEventFilter>
#include <QHash>
#include <QSet>

#include "src/dock/window_tracker/window_tracker.h"

namespace dock {

/**
 * @brief EWMH window tracker on Qt's own XCB connection.
 *
 * @details Follows @c _NET_CLIENT_LIST and @c _NET_ACTIVE_WINDOW on the root
 *          window and the title/state properties of every client. Events
 *          arrive through a native event filter, so there is no polling and no
 *          second connection.
 */
class XcbWindowTracker : public WindowTracker,
    public QAbstractNativeEventFilter {
  Q_OBJECT

 public:
  explicit XcbWindowTracker(QObject* parent = nullptr);
  ~XcbWindowTracker() override;

  QList<WindowInfo> Windows() const override;
  void Activate(WindowId id) override;
  void Minimize(WindowId id) override;
  void Close(WindowId id) override;
  bool HasWorkspaces() const override { return has_workspaces_; }
  bool CanCapture() const override { return conn_ != nullptr; }
  void RequestCapture(WindowId id, const QSize& max_size) override;

  bool nativeEventFilter(const QByteArray& event_type, void* message,
    qintptr* result) override;

 private:
  struct Atoms;

  void RefreshClientList();
  void RefreshActiveWindow();
  /// Reads the workspace shown. Returns whether it is another than before.
  bool ReadCurrentDesktop();
  void RefreshCurrentDesktop();
  bool OnCurrentDesktop(xcb_window_t window) const;
  /// Re-reads one client. Returns false if it should not be on the taskbar.
  bool ReadWindow(xcb_window_t window, WindowInfo* info);
  void UpdateWindow(xcb_window_t window);
  void SendRootMessage(xcb_window_t window, xcb_atom_t type, uint32_t d0,
    uint32_t d1 = 0, uint32_t d2 = 0);

  xcb_connection_t* conn_ = nullptr;
  xcb_window_t root_ = XCB_WINDOW_NONE;
  std::unique_ptr<Atoms> atoms_;

  /// Every client we watch, taskbar-worthy or not, so property changes
  /// can move a window onto or off the taskbar.
  QSet<xcb_window_t> watched_;
  QHash<xcb_window_t, WindowInfo> windows_;
  /// The _NET_WM_DESKTOP of each window in windows_.
  QHash<xcb_window_t, uint32_t> desktops_;
  uint32_t current_desktop_ = 0;
  bool has_workspaces_ = false;
  xcb_window_t active_ = XCB_WINDOW_NONE;
};

}  // namespace dock

#endif  // SRC_DOCK_WINDOW_TRACKER_XCB_WINDOW_TRACKER_H_
