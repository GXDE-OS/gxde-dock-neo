// SPDX-License-Identifier: GPL-3.0-or-later

#ifndef SRC_DOCK_DOCK_WINDOW_H_
#define SRC_DOCK_DOCK_WINDOW_H_

#include <QObject>
#include <QPointer>
#include <QRect>

class QQuickWindow;
class QScreen;

class QWindow;

namespace dock {

/**
 * @brief Places the dock window at the bottom of the primary screen and
 *        reserves its space, through layer-shell on Wayland and an EWMH dock
 *        window with a strut on X11.
 *
 * @details QML decides the window and panel sizes; this class only knows how
 *          to put a window of that size on screen. The window may be wider
 *          than the panel, so the panel can change width without the window
 *          moving: it then takes input, and on X11 shows, only where the
 *          panel is, so nothing depends on compositing.
 */
class DockWindow : public QObject {
  Q_OBJECT
  Q_PROPERTY(QRect screenGeometry READ ScreenGeometry
    NOTIFY ScreenGeometryChanged)

 public:
  explicit DockWindow(QObject* parent = nullptr);

  QRect ScreenGeometry() const;

  /// Takes charge of the dock window. Call once, before it is shown.
  Q_INVOKABLE void attach(QQuickWindow* window);
  /// Resizes the window to @p width x @p height and re-anchors it.
  Q_INVOKABLE void place(int width, int height);
  /// Limits the window to @p rect, in window coordinates: the panel.
  Q_INVOKABLE void setPanelRect(const QRect& rect);
  /// Limits another of the dock's windows, such as a popup, to @p rect in
  /// its own coordinates: input and drawing elsewhere go to what is below.
  Q_INVOKABLE void setWindowRect(QWindow* window, const QRect& rect);

 signals:
  void ScreenGeometryChanged();

 private:
  void TrackPrimaryScreen();
  void PlaceOnWayland();
  void PlaceOnX11();

  QQuickWindow* window_ = nullptr;
  QPointer<QScreen> screen_;
  QSize size_;
  bool x11_ = false;
  bool x11_properties_set_ = false;
};

}  // namespace dock

#endif  // SRC_DOCK_DOCK_WINDOW_H_
