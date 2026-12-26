// SPDX-License-Identifier: GPL-3.0-or-later

#ifndef SRC_DOCK_DOCK_WINDOW_H_
#define SRC_DOCK_DOCK_WINDOW_H_

#include <QAbstractNativeEventFilter>
#include <QObject>
#include <QPointer>
#include <QRect>

class QQuickWindow;
class QScreen;

class QWindow;

namespace dock {

/**
 * @brief Places the dock window along one edge of the primary screen and
 *        reserves its space, through layer-shell on Wayland and an EWMH dock
 *        window with a strut on X11.
 *
 * @details QML decides the window and panel sizes; this class only knows how
 *          to put a window of that size on screen, centred along its edge.
 *          The window may be longer than the panel, so the panel can change
 *          length without the window moving: it then takes input, and on X11
 *          shows, only where the panel is, so nothing depends on compositing.
 */
class DockWindow : public QObject, public QAbstractNativeEventFilter {
  Q_OBJECT
  Q_PROPERTY(QRect screenGeometry READ ScreenGeometry
    NOTIFY ScreenGeometryChanged)
  /// The edge: "top", "right", "bottom" or "left". Takes effect with the
  /// next place(), with the size for that edge.
  Q_PROPERTY(QString position READ Position WRITE SetPosition
    NOTIFY PositionChanged)
  /// Whether windows keep out of the dock's space. A dock that hides
  /// reserves none.
  Q_PROPERTY(bool reserve READ Reserve WRITE SetReserve NOTIFY ReserveChanged)
  /// How much of the window's thickness, on its side away from the screen
  /// edge, is the panel's shadow: drawn, but neither reserved nor taking
  /// input. Takes effect with the next place().
  Q_PROPERTY(int shadow READ Shadow WRITE SetShadow NOTIFY ShadowChanged)
  /// Whether what the window leaves transparent shows what is below, so a
  /// shadow can be drawn: always on Wayland, with a compositing manager on
  /// X11.
  Q_PROPERTY(bool composited READ Composited NOTIFY CompositedChanged)

 public:
  explicit DockWindow(QObject* parent = nullptr);

  QRect ScreenGeometry() const;
  QString Position() const { return position_; }
  void SetPosition(const QString& position);
  bool Reserve() const { return reserve_; }
  void SetReserve(bool reserve);
  int Shadow() const { return shadow_; }
  void SetShadow(int shadow);
  bool Composited() const { return composited_; }
  /// Where the panel is on the screen, without its shadow, in logical
  /// coordinates. Of a hidden dock, the strip that brings it back.
  QRect PanelGeometry() const { return panel_geometry_; }

  /// Takes charge of the dock window. Call once, before it is shown.
  Q_INVOKABLE void attach(QQuickWindow* window);
  /// Resizes the window to @p width x @p height and re-anchors it.
  Q_INVOKABLE void place(int width, int height);
  /// Limits the window's input to @p input and its drawing to @p shown, in
  /// window coordinates: the panel, and the panel with its shadow.
  Q_INVOKABLE void setPanelRect(const QRect& input, const QRect& shown);
  /// Limits another of the dock's windows, such as a popup, to @p rect in
  /// its own coordinates: input and drawing elsewhere go to what is below.
  Q_INVOKABLE void setWindowRect(QWindow* window, const QRect& rect);

 signals:
  void ScreenGeometryChanged();
  void PositionChanged();
  void ReserveChanged();
  void ShadowChanged();
  void CompositedChanged();
  void PanelGeometryChanged();

 private:
  bool nativeEventFilter(const QByteArray& event_type, void* message,
                         qintptr* result) override;
  void TrackPrimaryScreen();
  /// Follows the X11 compositing manager coming and going.
  void WatchCompositor();
  void UpdateComposited();
  void SetInputShape(const QRect& rect);
  void UpdatePanelGeometry();
  void PlaceOnWayland();
  void PlaceOnX11();
  bool Vertical() const;
  /// Where the window goes on the screen, in logical coordinates.
  QRect Geometry() const;

  QQuickWindow* window_ = nullptr;
  QPointer<QScreen> screen_;
  QSize size_;
  // The panel in the window, and on the screen.
  QRect panel_;
  QRect panel_geometry_;
  QString position_ = QStringLiteral("bottom");
  bool reserve_ = true;
  int shadow_ = 0;
  bool composited_ = true;
  // _NET_WM_CM_Sn, owned by the X11 compositing manager.
  uint32_t cm_selection_ = 0;
  uint8_t xfixes_event_base_ = 0;
  bool x11_ = false;
  bool x11_properties_set_ = false;
};

}  // namespace dock

#endif  // SRC_DOCK_DOCK_WINDOW_H_
