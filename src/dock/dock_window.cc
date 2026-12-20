// SPDX-License-Identifier: GPL-3.0-or-later

#include "src/dock/dock_window.h"

#include <xcb/xcb.h>

#include <cstdlib>
#include <cstring>

#include <QGuiApplication>
#include <QQuickWindow>
#include <QScreen>

#include "absl/log/log.h"

#ifdef HUSKY_USE_VENDORED_LAYERSHELLQT
#include "lib/3rdparty/layer-shell-qt/src/interfaces/window.h"
#else
#include <LayerShellQt/window.h>
#endif

namespace dock {
namespace {

xcb_atom_t Atom(xcb_connection_t* conn, const char* name) {
  xcb_intern_atom_reply_t* reply = xcb_intern_atom_reply(conn,
    xcb_intern_atom(conn, 0, static_cast<uint16_t>(std::strlen(name)), name),
    nullptr);
  const xcb_atom_t atom = reply != nullptr ? reply->atom : XCB_ATOM_NONE;
  std::free(reply);
  return atom;
}

}  // namespace

DockWindow::DockWindow(QObject* parent)
    : QObject(parent),
      x11_(QGuiApplication::platformName() == QLatin1String("xcb")) {
  TrackPrimaryScreen();
  connect(qGuiApp, &QGuiApplication::primaryScreenChanged, this,
    &DockWindow::TrackPrimaryScreen);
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
  }
  if (screen_) {
    window_->setScreen(screen_);
  }
}

QRect DockWindow::ScreenGeometry() const {
  return screen_ ? screen_->geometry() : QRect();
}

void DockWindow::TrackPrimaryScreen() {
  if (screen_) {
    disconnect(screen_, nullptr, this, nullptr);
  }
  screen_ = QGuiApplication::primaryScreen();
  if (screen_) {
    if (window_ != nullptr) {
      window_->setScreen(screen_);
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
  if (!window_->isVisible()) {
    window_->show();
  }
}

void DockWindow::setWindowRect(QWindow* window, const QRect& rect) {
  if (window == nullptr) return;
  const QRegion mask(rect);
  if (window->mask() != mask) window->setMask(mask);
}

void DockWindow::setPanelRect(const QRect& rect) {
  if (window_ == nullptr) {
    return;
  }
  // The whole window needs no mask.
  const QRegion mask = rect.contains(QRect(QPoint(), window_->size()))
    ? QRegion() : QRegion(rect);
  if (window_->mask() != mask) {
    window_->setMask(mask);
  }
}

void DockWindow::PlaceOnWayland() {
  auto* layer = LayerShellQt::Window::get(window_);
  // Anchored to the bottom edge only: the compositor centres the surface
  // horizontally, which is what the fashion mode needs, and a full-width
  // surface simply fills the edge.
  layer->setAnchors(LayerShellQt::Window::AnchorBottom);
  layer->setExclusiveZone(size_.height());
  layer->setDesiredSize(size_);

  // The compositor places the surface, but Qt still believes it is at the
  // top left of the screen and puts popups (tips, menus, previews) relative
  // to that, so they land on the dock instead of above it. Tell Qt where
  // the surface really is; the layer shell ignores the position itself.
  const QRect screen = screen_->geometry();
  window_->setPosition(screen.x() + (screen.width() - size_.width()) / 2,
    screen.y() + screen.height() - size_.height());
}

void DockWindow::PlaceOnX11() {
  const QRect screen = screen_->geometry();
  const QRect geometry(screen.x() + (screen.width() - size_.width()) / 2,
    screen.y() + screen.height() - size_.height(),
    size_.width(), size_.height());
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

  // Struts are in device pixels of the whole X screen.
  const qreal ratio = screen_->devicePixelRatio();
  const QRect device(qRound(geometry.x() * ratio), qRound(geometry.y() * ratio),
    qRound(geometry.width() * ratio), qRound(geometry.height() * ratio));
  const xcb_screen_t* root_screen =
    xcb_setup_roots_iterator(xcb_get_setup(conn)).data;
  const uint32_t bottom = root_screen->height_in_pixels - device.y();

  const uint32_t strut[4] = {0, 0, 0, bottom};
  xcb_change_property(conn, XCB_PROP_MODE_REPLACE, xwin,
    Atom(conn, "_NET_WM_STRUT"), XCB_ATOM_CARDINAL, 32, 4, strut);

  const uint32_t strut_partial[12] = {
    0, 0, 0, bottom,          // left, right, top, bottom
    0, 0, 0, 0,               // left and right start/end y
    0, 0,                     // top start/end x
    static_cast<uint32_t>(device.left()),
    static_cast<uint32_t>(device.right()),  // bottom start/end x
  };
  xcb_change_property(conn, XCB_PROP_MODE_REPLACE, xwin,
    Atom(conn, "_NET_WM_STRUT_PARTIAL"), XCB_ATOM_CARDINAL, 32, 12,
    strut_partial);
  xcb_flush(conn);
}

}  // namespace dock
