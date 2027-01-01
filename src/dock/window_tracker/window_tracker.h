// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_WINDOW_TRACKER_WINDOW_TRACKER_H_
#define SRC_DOCK_WINDOW_TRACKER_WINDOW_TRACKER_H_

#include <memory>

#include <QImage>
#include <QList>
#include <QObject>
#include <QSize>
#include <QString>
#include <QStringList>

namespace dock {

/// Opaque, tracker-scoped window handle. Never zero for a live window.
using WindowId = quint64;

struct WindowInfo {
  WindowId id = 0;
  /// Identifiers that may name the window's application, best first:
  /// the Wayland app_id, or the X11 WM_CLASS class and instance.
  QStringList app_ids;
  QString title;
  quint32 pid = 0;
  bool active = false;
  bool minimized = false;
  bool demands_attention = false;
  /// False only for a window the tracker knows to be on other workspaces.
  bool on_current_workspace = true;
  /// The compositor's own name for the window, where it tells one.
  QString uuid;

  bool operator==(const WindowInfo& other) const {
    return id == other.id && app_ids == other.app_ids && title == other.title
      && pid == other.pid && active == other.active
      && minimized == other.minimized
      && demands_attention == other.demands_attention
      && on_current_workspace == other.on_current_workspace
      && uuid == other.uuid;
  }
};

/**
 * @brief Lists the session's toplevel windows and acts on them.
 *
 * @details One implementation per windowing protocol. Implementations only
 *          report windows that belong on a taskbar, and never the dock's own.
 */
class WindowTracker : public QObject {
  Q_OBJECT

 public:
  explicit WindowTracker(QObject* parent = nullptr) : QObject(parent) {}
  ~WindowTracker() override = default;

  virtual QList<WindowInfo> Windows() const = 0;

  virtual void Activate(WindowId id) = 0;
  virtual void Minimize(WindowId id) = 0;
  virtual void Close(WindowId id) = 0;

  /// Whether windows are known to be on one workspace or another.
  virtual bool HasWorkspaces() const { return false; }

  /// Whether RequestCapture can deliver window contents at all.
  virtual bool CanCapture() const { return false; }
  /**
   * @brief Asks for a picture of the window's contents.
   *
   * @details The answer arrives later through Captured, scaled to fit in
   *          max_size; a window that cannot be captured gets a null image.
   */
  virtual void RequestCapture(WindowId id, const QSize& max_size);

 signals:
  /// Emitted for a new window and for every change of a known one.
  void WindowUpdated(const dock::WindowInfo& info);
  void WindowRemoved(dock::WindowId id);
  /// Another workspace is shown: on_current_workspace of any of Windows()
  /// may have changed, and HasWorkspaces with it.
  void CurrentWorkspaceChanged();
  void Captured(dock::WindowId id, const QImage& image);
  void CanCaptureChanged();
};

/// Picks the tracker for the running session.
std::unique_ptr<WindowTracker> CreateWindowTracker(QObject* parent = nullptr);

}  // namespace dock

Q_DECLARE_METATYPE(dock::WindowInfo)

#endif  // SRC_DOCK_WINDOW_TRACKER_WINDOW_TRACKER_H_
