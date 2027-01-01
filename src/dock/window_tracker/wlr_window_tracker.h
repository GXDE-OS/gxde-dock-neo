// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_WINDOW_TRACKER_WLR_WINDOW_TRACKER_H_
#define SRC_DOCK_WINDOW_TRACKER_WLR_WINDOW_TRACKER_H_

#include <QHash>
#include <QtWaylandClient/QWaylandClientExtension>

#include "qwayland-wlr-foreign-toplevel-management-unstable-v1.h"
#include "src/dock/window_tracker/window_tracker.h"

namespace dock {

class WlrToplevel;
class ExtWindowCapture;

/// Binds the zwlr_foreign_toplevel_manager_v1 global.
class WlrToplevelManager
    : public QWaylandClientExtensionTemplate<WlrToplevelManager>,
      public QtWayland::zwlr_foreign_toplevel_manager_v1 {
  Q_OBJECT

 public:
  WlrToplevelManager();
  ~WlrToplevelManager() override;

 signals:
  void ToplevelCreated(struct ::zwlr_foreign_toplevel_handle_v1* handle);

 protected:
  void zwlr_foreign_toplevel_manager_v1_toplevel(
    struct ::zwlr_foreign_toplevel_handle_v1* handle) override;
};

/**
 * @brief Window tracker on wlr-foreign-toplevel-management, for wlroots
 *        compositors such as GXDE-Wlcom.
 */
class WlrWindowTracker : public WindowTracker {
  Q_OBJECT

 public:
  explicit WlrWindowTracker(QObject* parent = nullptr);
  ~WlrWindowTracker() override;

  QList<WindowInfo> Windows() const override;
  void Activate(WindowId id) override;
  void Minimize(WindowId id) override;
  void Close(WindowId id) override;
  bool CanCapture() const override;
  void RequestCapture(WindowId id, const QSize& max_size) override;

 private:
  void OnToplevelCreated(struct ::zwlr_foreign_toplevel_handle_v1* handle);
  void OnToplevelDone(WlrToplevel* toplevel);
  void OnToplevelClosed(WlrToplevel* toplevel);

  WlrToplevelManager* manager_ = nullptr;
  ExtWindowCapture* capture_ = nullptr;
  WindowId next_id_ = 1;
  QHash<WindowId, WlrToplevel*> toplevels_;
  /// Toplevels currently reported through WindowUpdated.
  QHash<WindowId, WindowInfo> windows_;
};

}  // namespace dock

#endif  // SRC_DOCK_WINDOW_TRACKER_WLR_WINDOW_TRACKER_H_
