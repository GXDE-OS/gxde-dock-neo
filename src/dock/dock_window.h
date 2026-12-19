// SPDX-License-Identifier: GPL-3.0-or-later

#ifndef SRC_DOCK_DOCK_WINDOW_H_
#define SRC_DOCK_DOCK_WINDOW_H_

#include <QObject>
#include <QPointer>
#include <QRect>

class QQuickWindow;
class QScreen;

namespace dock {

/**
 * @brief Places the dock window at the bottom of the primary screen and
 *        reserves its space, through layer-shell on Wayland and an EWMH dock
 *        window with a strut on X11.
 *
 * @details QML decides the panel size; this class only knows how to put a
 *          window of that size on screen. The window is exactly as large as
 *          the visible panel, so nothing depends on compositing.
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
