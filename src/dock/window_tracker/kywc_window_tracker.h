// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_WINDOW_TRACKER_KYWC_WINDOW_TRACKER_H_
#define SRC_DOCK_WINDOW_TRACKER_KYWC_WINDOW_TRACKER_H_

#include <QHash>
#include <QString>

#include "src/dock/window_tracker/window_tracker.h"

namespace dock {

class ExtWindowCapture;
class KywcToplevel;
class KywcToplevelManager;
class KywcWorkspaceManager;

/**
 * @brief Window tracker on flakewm's own toplevel and workspace protocols.
 *
 * @details Unlike wlr-foreign-toplevel-management they tell which
 *          workspaces a window is on, and its process and uuid.
 */
class KywcWindowTracker : public WindowTracker {
  Q_OBJECT

 public:
  explicit KywcWindowTracker(QObject* parent = nullptr);
  ~KywcWindowTracker() override;

  /// Whether the compositor has the protocols. Known once constructed.
  bool Available() const;

  QList<WindowInfo> Windows() const override;
  void Activate(WindowId id) override;
  void Minimize(WindowId id) override;
  void Close(WindowId id) override;
  bool HasWorkspaces() const override { return !current_workspace_.isEmpty(); }
  bool CanCapture() const override;
  void RequestCapture(WindowId id, const QSize& max_size) override;

 private:
  void OnToplevelDone(KywcToplevel* toplevel);
  void OnToplevelClosed(KywcToplevel* toplevel);
  void OnWorkspacesDone();
  bool OnCurrentWorkspace(const KywcToplevel& toplevel) const;

  KywcWorkspaceManager* workspaces_ = nullptr;
  KywcToplevelManager* manager_ = nullptr;
  ExtWindowCapture* capture_ = nullptr;
  WindowId next_id_ = 1;
  QHash<WindowId, KywcToplevel*> toplevels_;
  /// Toplevels currently reported through WindowUpdated.
  QHash<WindowId, WindowInfo> windows_;
  /// The uuid of the workspace shown; empty until the compositor tells.
  QString current_workspace_;
};

}  // namespace dock

#endif  // SRC_DOCK_WINDOW_TRACKER_KYWC_WINDOW_TRACKER_H_
