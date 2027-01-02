// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/dock_window.h"

#include <wayland-client-protocol.h>
#include <xcb/shape.h>
#include <xcb/xcb.h>
#include <xcb/xfixes.h>

#include <cstdlib>
#include <cstring>

#include <QCoreApplication>
#include <QEvent>
#include <QGuiApplication>
#include <QLibraryInfo>
#include <QMouseEvent>
#include <QPointingDevice>
#include <QQuickWindow>
#include <QScreen>
#include <QStringList>
#include <QVersionNumber>
#include <QtGlobal>

#if QT_VERSION < QT_VERSION_CHECK(6, 9, 0)
#include "qpa/qplatformnativeinterface.h"
#endif

#include "absl/log/log.h"
#include "src/dock/primary_output.h"

#ifdef HUSKY_USE_VENDORED_LAYERSHELLQT
#include "lib/3rdparty/layer-shell-qt/src/interfaces/window.h"
#else
#include <LayerShellQt/window.h>
#endif

namespace dock {
namespace {

// How long the pointer may be off the dock window, a button held, before the
// release counts as lost. flakewm leaves and enters again within a frame or
// two while a drag goes on.
constexpr int kLostReleaseDelay = 200;
// The same, for a pointer that came back and then rests on the dock. After
// coming back, the release may be lost without the pointer leaving again.
constexpr int kLostReleaseRestDelay = 1000;

xcb_atom_t Atom(xcb_connection_t* conn, const char* name) {
  xcb_intern_atom_reply_t* reply = xcb_intern_atom_reply(conn,
    xcb_intern_atom(conn, 0, static_cast<uint16_t>(std::strlen(name)), name),
    nullptr);
  const xcb_atom_t atom = reply != nullptr ? reply->atom : XCB_ATOM_NONE;
  std::free(reply);
  return atom;
}

xcb_connection_t* X11Connection() {
  auto* x11 = qGuiApp->nativeInterface<QNativeInterface::QX11Application>();
  return x11 != nullptr ? x11->connection() : nullptr;
}

xcb_window_t RootWindow(xcb_connection_t* conn) {
  return xcb_setup_roots_iterator(xcb_get_setup(conn)).data->root;
}

}  // namespace

DockWindow::DockWindow(QObject* parent)
    : QObject(parent),
      x11_(QGuiApplication::platformName() == QLatin1String("xcb")) {
  TrackPrimaryScreen();
  connect(qGuiApp, &QGuiApplication::primaryScreenChanged, this,
    &DockWindow::TrackPrimaryScreen);
  if (x11_) {
    WatchCompositor();
  } else {
    primary_output_ = new PrimaryOutput();
    primary_output_->setParent(this);
    connect(primary_output_, &PrimaryOutput::NameChanged, this,
      &DockWindow::TrackPrimaryScreen);
    connect(qGuiApp, &QGuiApplication::screenAdded, this,
      &DockWindow::TrackPrimaryScreen);
  }
  lost_release_.setSingleShot(true);
  connect(&lost_release_, &QTimer::timeout, this, &DockWindow::EndLostPress);
}

void DockWindow::WatchCompositor() {
  xcb_connection_t* conn = X11Connection();
  if (conn == nullptr) {
    return;
  }
  cm_selection_ = Atom(conn, "_NET_WM_CM_S0");
  const xcb_query_extension_reply_t* xfixes =
    xcb_get_extension_data(conn, &xcb_xfixes_id);
  if (xfixes != nullptr && xfixes->present) {
    std::free(xcb_xfixes_query_version_reply(conn,
      xcb_xfixes_query_version(conn, XCB_XFIXES_MAJOR_VERSION,
        XCB_XFIXES_MINOR_VERSION), nullptr));
    xfixes_event_base_ = xfixes->first_event;
    xcb_xfixes_select_selection_input(conn, RootWindow(conn), cm_selection_,
      XCB_XFIXES_SELECTION_EVENT_MASK_SET_SELECTION_OWNER
      | XCB_XFIXES_SELECTION_EVENT_MASK_SELECTION_WINDOW_DESTROY
      | XCB_XFIXES_SELECTION_EVENT_MASK_SELECTION_CLIENT_CLOSE);
    xcb_flush(conn);
    qGuiApp->installNativeEventFilter(this);
  }
  UpdateComposited();
}

void DockWindow::UpdateComposited() {
  xcb_connection_t* conn = X11Connection();
  if (conn == nullptr) {
    return;
  }
  xcb_get_selection_owner_reply_t* reply = xcb_get_selection_owner_reply(conn,
    xcb_get_selection_owner(conn, cm_selection_), nullptr);
  const bool composited = reply != nullptr && reply->owner != XCB_NONE;
  std::free(reply);
  if (composited != composited_) {
    composited_ = composited;
    emit CompositedChanged();
  }
}

bool DockWindow::nativeEventFilter(const QByteArray& event_type,
                                   void* message, qintptr* /*result*/) {
  if (xfixes_event_base_ == 0 || event_type != "xcb_generic_event_t") {
    return false;
  }
  const auto* event = static_cast<xcb_generic_event_t*>(message);
  if ((event->response_type & ~0x80)
      == xfixes_event_base_ + XCB_XFIXES_SELECTION_NOTIFY) {
    const auto* notify =
      reinterpret_cast<const xcb_xfixes_selection_notify_event_t*>(event);
    if (notify->selection == cm_selection_) {
      UpdateComposited();
    }
  }
  return false;
}

void DockWindow::attach(QQuickWindow* window) {
  if (window_ != nullptr || window == nullptr) {
    return;
  }
  window_ = window;
  window_->setFlags(window_->flags() | Qt::FramelessWindowHint
    | Qt::WindowDoesNotAcceptFocus);
  window_->setColor(Qt::transparent);

  if (!x11_) {
    auto* layer = LayerShellQt::Window::get(window_);
    layer->setLayer(LayerShellQt::Window::LayerTop);
    layer->setKeyboardInteractivity(
      LayerShellQt::Window::KeyboardInteractivityNone);
    layer->setScope(QStringLiteral("dock"));
    window_->installEventFilter(this);
  }
  if (screen_) {
    MoveToScreen();
  }
}

// While a button is held, Wayland keeps the pointer on the surface it was
// pressed on. flakewm may take it away all the same, and then the release
// never comes: the item pressed would keep the pointer to itself, leaving
// the dock dead to it, and a drag would never end.
bool DockWindow::eventFilter(QObject* watched, QEvent* event) {
  if (watched != window_ && event->type() == QEvent::Expose) {
    // A shadowed popup, about to draw its first frame. Qt has sent its
    // margins, but would only commit them with that frame, which also maps
    // the popup. flakewm starts its fade-in on the map, before it takes the
    // margins in, and blurs beside the panel until the fade ends. A commit
    // without a frame gets them there first.
    auto* popup = qobject_cast<QWindow*>(watched);
    if (popup != nullptr && popup->isExposed()) {
      popup->removeEventFilter(this);
      // The window id is the wl_surface since Qt 6.9. Before that it is a
      // dummy id, and the platform interface gives the surface, through
      // QtGui's private header: the blur would be off the panel during
      // the fade there without this commit.
      wl_surface* surface = nullptr;
#if QT_VERSION >= QT_VERSION_CHECK(6, 9, 0)
      static const bool id_is_surface =
        QLibraryInfo::version() >= QVersionNumber(6, 9);
      if (id_is_surface && popup->winId() != 0) {
        surface = reinterpret_cast<wl_surface*>(popup->winId());
      }
#else
      if (QPlatformNativeInterface* native =
            QGuiApplication::platformNativeInterface()) {
        surface = static_cast<wl_surface*>(
          native->nativeResourceForWindow("surface", popup));
      }
#endif
      if (surface != nullptr) {
        wl_surface_commit(surface);
      }
    }
  }
  if (watched == window_) {
    switch (event->type()) {
      case QEvent::Leave:
        // The system's drag and drop takes the pointer away rightly.
        if (QGuiApplication::mouseButtons() != Qt::NoButton
            && !release_lost_ && !system_drag_) {
          grab_broken_ = true;
          lost_release_.start(kLostReleaseDelay);
        }
        break;
      case QEvent::MouseButtonPress:
        press_device_ = static_cast<QMouseEvent*>(event)->pointingDevice();
        [[fallthrough]];
      case QEvent::MouseButtonRelease:
        release_lost_ = false;
        grab_broken_ = false;
        lost_release_.stop();
        break;
      case QEvent::Enter:
      case QEvent::MouseMove:
        if (grab_broken_) {
          lost_release_.start(kLostReleaseRestDelay);
        }
        if (release_lost_ && event->type() == QEvent::MouseMove) {
          // Qt still counts the button as held, and would hover nothing.
          const auto* move = static_cast<QMouseEvent*>(event);
          if (move->buttons() != Qt::NoButton) {
            QMouseEvent hover(QEvent::MouseMove, move->position(),
              move->scenePosition(), move->globalPosition(), Qt::NoButton,
              Qt::NoButton, move->modifiers(), move->pointingDevice());
            QCoreApplication::sendEvent(window_, &hover);
            return true;
          }
        }
        break;
      default:
        break;
    }
  }
  return QObject::eventFilter(watched, event);
}

void DockWindow::EndLostPress() {
  const Qt::MouseButtons held = QGuiApplication::mouseButtons();
  if (window_ == nullptr || system_drag_ || held == Qt::NoButton
      || press_device_ == nullptr) {
    return;
  }
  LOG(INFO) << "The pointer left with a button held, releasing it.";
  // Off every item, so that it ends the press without a click.
  const QPointF outside(-1, -1);
  for (const Qt::MouseButton button :
       {Qt::LeftButton, Qt::MiddleButton, Qt::RightButton}) {
    if (held.testFlag(button)) {
      QMouseEvent release(QEvent::MouseButtonRelease, outside, outside,
        window_->mapToGlobal(outside), button, Qt::NoButton, Qt::NoModifier,
        press_device_);
      QCoreApplication::sendEvent(window_, &release);
    }
  }
  release_lost_ = true;
  grab_broken_ = false;
}

void DockWindow::SetSystemDrag(bool system_drag) {
  if (system_drag == system_drag_) {
    return;
  }
  system_drag_ = system_drag;
  if (system_drag) {
    grab_broken_ = false;
    lost_release_.stop();
  }
  emit SystemDragChanged();
}

QRect DockWindow::ScreenGeometry() const {
  return screen_ ? screen_->geometry() : QRect();
}

QScreen* DockWindow::PrimaryScreen() const {
  if (primary_output_ != nullptr) {
    const QList<QScreen*> screens = QGuiApplication::screens();
    for (QScreen* screen : screens) {
      if (screen->name() == primary_output_->Name()) {
        return screen;
      }
    }
  }
  return QGuiApplication::primaryScreen();
}

void DockWindow::TrackPrimaryScreen() {
  if (screen_) {
    disconnect(screen_, nullptr, this, nullptr);
  }
  screen_ = PrimaryScreen();
  if (screen_) {
    if (window_ != nullptr) {
      MoveToScreen();
    }
    connect(screen_, &QScreen::geometryChanged, this,
      &DockWindow::TrackPrimaryScreen);
  }
  emit ScreenGeometryChanged();
  // The struts and the centred position depend on the screen.
  if (!size_.isEmpty()) {
    place(size_.width(), size_.height());
  }
}

void DockWindow::MoveToScreen() {
  if (!x11_ && window_screen_ != screen_ && window_->handle() != nullptr) {
    EndLostPress();
    window_->destroy();
  }

  window_->setScreen(screen_);
  window_screen_ = screen_;
}

void DockWindow::place(int width, int height) {
  if (window_ == nullptr || width <= 0 || height <= 0 || !screen_) {
    return;
  }
  size_ = QSize(width, height);
  window_->resize(size_);
  window_->setMinimumSize(size_);
  window_->setMaximumSize(size_);

  if (x11_) {
    PlaceOnX11();
  } else {
    PlaceOnWayland();
  }
  UpdatePanelGeometry();
  if (!window_->isVisible()) {
    window_->show();
  }
}

void DockWindow::prepareShadowedPopup(QWindow* window) {
  if (window == nullptr || x11_) return;
  if (window->handle() == nullptr) window->create();
  window->installEventFilter(this);
}

bool DockWindow::placesPopupsByWindow() const {
  return !x11_ && QLibraryInfo::version() < QVersionNumber(6, 11);
}

void DockWindow::setWindowRect(QWindow* window, const QRect& rect) {
  if (window == nullptr) return;
  const QRegion mask(rect);
  if (window->mask() != mask) window->setMask(mask);
}

void DockWindow::setPanelRect(const QRect& input, const QRect& shown) {
  if (window_ == nullptr) {
    return;
  }
  const QRect whole(QPoint(), window_->size());
  // On Wayland the mask is the input region only, and the shadow outside
  // it still shows. On X11 it is the window's shape, input and drawing
  // both, so there it is what shows, and the input is narrowed after.
  const QRect masked = x11_ ? shown : input;
  // The whole window needs no mask.
  const QRegion mask = masked.contains(whole) ? QRegion() : QRegion(masked);
  if (window_->mask() != mask) {
    window_->setMask(mask);
  }
  if (x11_) {
    SetInputShape(input.contains(whole) ? QRect() : input);
  }
  panel_ = input;
  UpdatePanelGeometry();
}

void DockWindow::UpdatePanelGeometry() {
  if (!screen_ || size_.isEmpty() || panel_.isEmpty()) {
    return;
  }
  const QRect geometry = panel_.translated(Geometry().topLeft());
  if (geometry != panel_geometry_) {
    panel_geometry_ = geometry;
    emit PanelGeometryChanged();
  }
}

void DockWindow::SetInputShape(const QRect& rect) {
  xcb_connection_t* conn = X11Connection();
  if (conn == nullptr) {
    return;
  }
  const auto xwin = static_cast<xcb_window_t>(window_->winId());
  if (rect.isNull()) {
    // No input shape: the input is the window's shape.
    xcb_shape_mask(conn, XCB_SHAPE_SO_SET, XCB_SHAPE_SK_INPUT, xwin, 0, 0,
      XCB_PIXMAP_NONE);
  } else {
    const qreal ratio = window_->devicePixelRatio();
    const xcb_rectangle_t device = {
      static_cast<int16_t>(qRound(rect.x() * ratio)),
      static_cast<int16_t>(qRound(rect.y() * ratio)),
      static_cast<uint16_t>(qRound(rect.width() * ratio)),
      static_cast<uint16_t>(qRound(rect.height() * ratio))};
    xcb_shape_rectangles(conn, XCB_SHAPE_SO_SET, XCB_SHAPE_SK_INPUT,
      XCB_CLIP_ORDERING_UNSORTED, xwin, 0, 0, 1, &device);
  }
  xcb_flush(conn);
}

void DockWindow::SetPosition(const QString& position) {
  static const QStringList kPositions = {QStringLiteral("top"),
    QStringLiteral("right"), QStringLiteral("bottom"), QStringLiteral("left")};
  if (position == position_ || !kPositions.contains(position)) {
    return;
  }
  // Applied by the next place(), which comes with the size for the edge:
  // placed now, the old size would reserve a whole edge's length on the new
  // edge for a moment.
  position_ = position;
  emit PositionChanged();
}

void DockWindow::SetReserve(bool reserve) {
  if (reserve == reserve_) {
    return;
  }
  reserve_ = reserve;
  emit ReserveChanged();
  if (!size_.isEmpty()) {
    place(size_.width(), size_.height());
  }
}

void DockWindow::SetShadow(int shadow) {
  shadow = qMax(0, shadow);
  if (shadow == shadow_) {
    return;
  }
  // Applied by the next place(), which comes with the size for it.
  shadow_ = shadow;
  emit ShadowChanged();
}

bool DockWindow::Vertical() const {
  return position_ == QLatin1String("left")
    || position_ == QLatin1String("right");
}

QRect DockWindow::Geometry() const {
  const QRect screen = screen_->geometry();
  QRect geometry(QPoint(), size_);
  // Centred along the edge.
  geometry.moveCenter(screen.center());
  if (position_ == QLatin1String("top")) {
    geometry.moveTop(screen.top());
  } else if (position_ == QLatin1String("left")) {
    geometry.moveLeft(screen.left());
  } else if (position_ == QLatin1String("right")) {
    geometry.moveRight(screen.right());
  } else {
    geometry.moveBottom(screen.bottom());
  }
  // moveCenter rounds an odd difference the other way from the compositor.
  if (Vertical()) {
    geometry.moveTop(screen.y() + (screen.height() - size_.height()) / 2);
  } else {
    geometry.moveLeft(screen.x() + (screen.width() - size_.width()) / 2);
  }
  return geometry;
}

void DockWindow::PlaceOnWayland() {
  auto* layer = LayerShellQt::Window::get(window_);
  // Anchored to its edge only: the compositor centres the surface along
  // it, which is what the fashion mode needs, and a surface as long as the
  // edge simply fills it.
  using LayerShellQt::Window;
  Window::Anchors anchor = Window::AnchorBottom;
  if (position_ == QLatin1String("top")) {
    anchor = Window::AnchorTop;
  } else if (position_ == QLatin1String("left")) {
    anchor = Window::AnchorLeft;
  } else if (position_ == QLatin1String("right")) {
    anchor = Window::AnchorRight;
  }
  layer->setAnchors(anchor);
  // The shadow is on the side away from the edge, and reserves nothing.
  layer->setExclusiveZone(!reserve_ ? 0
    : qMax(0, (Vertical() ? size_.width() : size_.height()) - shadow_));
  layer->setDesiredSize(size_);

  // The compositor places the surface, but Qt still believes it is at the
  // top left of the screen and puts popups (tips, menus, previews) relative
  // to that, so they land on the dock instead of beside it. Tell Qt where
  // the surface really is; the layer shell ignores the position itself.
  window_->setPosition(Geometry().topLeft());
}

void DockWindow::PlaceOnX11() {
  const QRect geometry = Geometry();
  window_->setGeometry(geometry);

  auto* x11 = qGuiApp->nativeInterface<QNativeInterface::QX11Application>();
  if (x11 == nullptr) {
    return;
  }
  xcb_connection_t* conn = x11->connection();
  const auto xwin = static_cast<xcb_window_t>(window_->winId());

  if (!x11_properties_set_) {
    const xcb_atom_t type_dock = Atom(conn, "_NET_WM_WINDOW_TYPE_DOCK");
    xcb_change_property(conn, XCB_PROP_MODE_REPLACE, xwin,
      Atom(conn, "_NET_WM_WINDOW_TYPE"), XCB_ATOM_ATOM, 32, 1, &type_dock);
    const xcb_atom_t sticky = Atom(conn, "_NET_WM_STATE_STICKY");
    xcb_change_property(conn, XCB_PROP_MODE_REPLACE, xwin,
      Atom(conn, "_NET_WM_STATE"), XCB_ATOM_ATOM, 32, 1, &sticky);
    // All desktops.
    const uint32_t desktop = 0xFFFFFFFF;
    xcb_change_property(conn, XCB_PROP_MODE_REPLACE, xwin,
      Atom(conn, "_NET_WM_DESKTOP"), XCB_ATOM_CARDINAL, 32, 1, &desktop);
    x11_properties_set_ = true;
  }

  // Struts are in device pixels of the whole X screen, measured from its
  // edges.
  const qreal ratio = screen_->devicePixelRatio();
  const QRect device(qRound(geometry.x() * ratio), qRound(geometry.y() * ratio),
    qRound(geometry.width() * ratio), qRound(geometry.height() * ratio));
  const xcb_screen_t* root_screen =
    xcb_setup_roots_iterator(xcb_get_setup(conn)).data;

  // left, right, top, bottom, then the start and end of each along its
  // edge: left_start_y, left_end_y, right_start_y, right_end_y,
  // top_start_x, top_end_x, bottom_start_x, bottom_end_x.
  // The shadow, on the side away from the edge, reserves nothing.
  const int shadow = qRound(shadow_ * ratio);
  uint32_t strut_partial[12] = {};
  if (reserve_) {
    if (position_ == QLatin1String("top")) {
      strut_partial[2] = device.bottom() + 1 - shadow;
      strut_partial[8] = device.left();
      strut_partial[9] = device.right();
    } else if (position_ == QLatin1String("left")) {
      strut_partial[0] = device.right() + 1 - shadow;
      strut_partial[4] = device.top();
      strut_partial[5] = device.bottom();
    } else if (position_ == QLatin1String("right")) {
      strut_partial[1] = root_screen->width_in_pixels - device.x() - shadow;
      strut_partial[6] = device.top();
      strut_partial[7] = device.bottom();
    } else {
      strut_partial[3] = root_screen->height_in_pixels - device.y() - shadow;
      strut_partial[10] = device.left();
      strut_partial[11] = device.right();
    }
  }
  xcb_change_property(conn, XCB_PROP_MODE_REPLACE, xwin,
    Atom(conn, "_NET_WM_STRUT"), XCB_ATOM_CARDINAL, 32, 4, strut_partial);
  xcb_change_property(conn, XCB_PROP_MODE_REPLACE, xwin,
    Atom(conn, "_NET_WM_STRUT_PARTIAL"), XCB_ATOM_CARDINAL, 32, 12,
    strut_partial);
  xcb_flush(conn);
}

}  // namespace dock
