// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/window_tracker/xcb_window_tracker.h"

#include <unistd.h>

#include <cstdlib>
#include <cstring>
#include <vector>

#include <QCoreApplication>
#include <QGuiApplication>
#include <QImage>
#include <QTimer>

#include <xcb/composite.h>

#include "absl/log/log.h"

namespace dock {
namespace {

constexpr uint32_t kWmHintsUrgency = 1u << 8;
constexpr uint32_t kIconicState = 3;
// EWMH source indication: the request comes from a pager/taskbar.
constexpr uint32_t kSourcePager = 2;
// _NET_WM_DESKTOP of a window on all workspaces.
constexpr uint32_t kAllDesktops = 0xFFFFFFFF;

template <typename T>
struct FreeDeleter {
  void operator()(T* p) const { std::free(p); }
};
template <typename T>
using XcbReply = std::unique_ptr<T, FreeDeleter<T>>;

}  // namespace

struct XcbWindowTracker::Atoms {
  xcb_atom_t net_client_list;
  xcb_atom_t net_active_window;
  xcb_atom_t net_current_desktop;
  xcb_atom_t net_wm_desktop;
  xcb_atom_t net_wm_name;
  xcb_atom_t net_wm_pid;
  xcb_atom_t net_wm_state;
  xcb_atom_t net_wm_state_hidden;
  xcb_atom_t net_wm_state_skip_taskbar;
  xcb_atom_t net_wm_state_demands_attention;
  xcb_atom_t net_wm_window_type;
  xcb_atom_t net_wm_window_type_normal;
  xcb_atom_t net_wm_window_type_dialog;
  xcb_atom_t net_close_window;
  xcb_atom_t gtk_application_id;
  xcb_atom_t wm_change_state;
  xcb_atom_t utf8_string;
};

XcbWindowTracker::XcbWindowTracker(QObject* parent)
    : WindowTracker(parent), atoms_(std::make_unique<Atoms>()) {
  auto* x11 = qGuiApp->nativeInterface<QNativeInterface::QX11Application>();
  if (x11 == nullptr || x11->connection() == nullptr) {
    LOG(ERROR) << "XcbWindowTracker: no XCB connection, tracking disabled.";
    return;
  }
  conn_ = x11->connection();
  root_ = xcb_setup_roots_iterator(xcb_get_setup(conn_)).data->root;

  struct AtomRequest {
    xcb_atom_t* target;
    const char* name;
  };
  const AtomRequest requests[] = {
    {&atoms_->net_client_list, "_NET_CLIENT_LIST"},
    {&atoms_->net_active_window, "_NET_ACTIVE_WINDOW"},
    {&atoms_->net_current_desktop, "_NET_CURRENT_DESKTOP"},
    {&atoms_->net_wm_desktop, "_NET_WM_DESKTOP"},
    {&atoms_->net_wm_name, "_NET_WM_NAME"},
    {&atoms_->net_wm_pid, "_NET_WM_PID"},
    {&atoms_->net_wm_state, "_NET_WM_STATE"},
    {&atoms_->net_wm_state_hidden, "_NET_WM_STATE_HIDDEN"},
    {&atoms_->net_wm_state_skip_taskbar, "_NET_WM_STATE_SKIP_TASKBAR"},
    {&atoms_->net_wm_state_demands_attention,
      "_NET_WM_STATE_DEMANDS_ATTENTION"},
    {&atoms_->net_wm_window_type, "_NET_WM_WINDOW_TYPE"},
    {&atoms_->net_wm_window_type_normal, "_NET_WM_WINDOW_TYPE_NORMAL"},
    {&atoms_->net_wm_window_type_dialog, "_NET_WM_WINDOW_TYPE_DIALOG"},
    {&atoms_->net_close_window, "_NET_CLOSE_WINDOW"},
    {&atoms_->gtk_application_id, "_GTK_APPLICATION_ID"},
    {&atoms_->wm_change_state, "WM_CHANGE_STATE"},
    {&atoms_->utf8_string, "UTF8_STRING"},
  };

  // Send every request before waiting for the first reply.
  std::vector<xcb_intern_atom_cookie_t> cookies;
  for (const AtomRequest& request : requests) {
    cookies.push_back(xcb_intern_atom(conn_, 0,
      static_cast<uint16_t>(std::strlen(request.name)), request.name));
  }
  for (size_t i = 0; i < cookies.size(); ++i) {
    XcbReply<xcb_intern_atom_reply_t> reply(
      xcb_intern_atom_reply(conn_, cookies[i], nullptr));
    *requests[i].target = reply ? reply->atom : XCB_ATOM_NONE;
  }

  // Event masks are per client and Qt shares this connection: add to the
  // root window's mask instead of replacing it.
  XcbReply<xcb_get_window_attributes_reply_t> attributes(
    xcb_get_window_attributes_reply(conn_,
      xcb_get_window_attributes(conn_, root_), nullptr));
  const uint32_t root_mask = (attributes ? attributes->your_event_mask : 0)
    | XCB_EVENT_MASK_PROPERTY_CHANGE;
  xcb_change_window_attributes(conn_, root_, XCB_CW_EVENT_MASK, &root_mask);

  QCoreApplication::instance()->installNativeEventFilter(this);
  ReadCurrentDesktop();
  RefreshClientList();
  RefreshActiveWindow();
}

XcbWindowTracker::~XcbWindowTracker() {
  if (conn_ != nullptr) {
    QCoreApplication::instance()->removeNativeEventFilter(this);
  }
}

QList<WindowInfo> XcbWindowTracker::Windows() const {
  return windows_.values();
}

bool XcbWindowTracker::nativeEventFilter(const QByteArray& event_type,
    void* message, qintptr*) {
  if (event_type != "xcb_generic_event_t") {
    return false;
  }
  auto* event = static_cast<xcb_generic_event_t*>(message);
  if ((event->response_type & ~0x80) != XCB_PROPERTY_NOTIFY) {
    return false;
  }

  auto* notify = reinterpret_cast<xcb_property_notify_event_t*>(event);
  if (notify->window == root_) {
    if (notify->atom == atoms_->net_client_list) {
      RefreshClientList();
    } else if (notify->atom == atoms_->net_active_window) {
      RefreshActiveWindow();
    } else if (notify->atom == atoms_->net_current_desktop) {
      RefreshCurrentDesktop();
    }
  } else if (watched_.contains(notify->window)) {
    const xcb_atom_t atom = notify->atom;
    if (atom == atoms_->net_wm_name || atom == XCB_ATOM_WM_NAME
        || atom == atoms_->net_wm_state || atom == XCB_ATOM_WM_HINTS
        || atom == XCB_ATOM_WM_CLASS || atom == atoms_->net_wm_window_type
        || atom == atoms_->net_wm_desktop) {
      UpdateWindow(notify->window);
    }
  }
  // Qt must still see every event.
  return false;
}

void XcbWindowTracker::RefreshClientList() {
  XcbReply<xcb_get_property_reply_t> reply(xcb_get_property_reply(conn_,
    xcb_get_property(conn_, 0, root_, atoms_->net_client_list,
      XCB_ATOM_WINDOW, 0, UINT32_MAX / 4), nullptr));

  QSet<xcb_window_t> current;
  if (reply && reply->format == 32) {
    const auto* ids = static_cast<const xcb_window_t*>(
      xcb_get_property_value(reply.get()));
    const int count = xcb_get_property_value_length(reply.get())
      / static_cast<int>(sizeof(xcb_window_t));
    current = QSet<xcb_window_t>(ids, ids + count);
  }

  for (xcb_window_t window : current) {
    if (watched_.contains(window)) {
      continue;
    }
    watched_.insert(window);
    const uint32_t mask = XCB_EVENT_MASK_PROPERTY_CHANGE;
    xcb_change_window_attributes(conn_, window, XCB_CW_EVENT_MASK, &mask);
    UpdateWindow(window);
  }

  const QSet<xcb_window_t> gone = watched_ - current;
  for (xcb_window_t window : gone) {
    watched_.remove(window);
    desktops_.remove(window);
    if (windows_.remove(window) > 0) {
      emit WindowRemoved(window);
    }
  }
  xcb_flush(conn_);
}

void XcbWindowTracker::RefreshActiveWindow() {
  XcbReply<xcb_get_property_reply_t> reply(xcb_get_property_reply(conn_,
    xcb_get_property(conn_, 0, root_, atoms_->net_active_window,
      XCB_ATOM_WINDOW, 0, 1), nullptr));
  xcb_window_t active = XCB_WINDOW_NONE;
  if (reply && xcb_get_property_value_length(reply.get()) >= 4) {
    active = *static_cast<xcb_window_t*>(xcb_get_property_value(reply.get()));
  }
  if (active == active_) {
    return;
  }

  const xcb_window_t previous = active_;
  active_ = active;
  for (xcb_window_t window : {previous, active}) {
    auto it = windows_.find(window);
    if (it != windows_.end()) {
      it->active = window == active_;
      emit WindowUpdated(*it);
    }
  }
}

bool XcbWindowTracker::ReadCurrentDesktop() {
  XcbReply<xcb_get_property_reply_t> reply(xcb_get_property_reply(conn_,
    xcb_get_property(conn_, 0, root_, atoms_->net_current_desktop,
      XCB_ATOM_CARDINAL, 0, 1), nullptr));
  const bool known = reply && xcb_get_property_value_length(reply.get()) >= 4;
  const uint32_t current = known
    ? *static_cast<uint32_t*>(xcb_get_property_value(reply.get())) : 0;
  if (known == has_workspaces_ && current == current_desktop_) {
    return false;
  }
  has_workspaces_ = known;
  current_desktop_ = current;
  return true;
}

void XcbWindowTracker::RefreshCurrentDesktop() {
  if (!ReadCurrentDesktop()) {
    return;
  }
  for (auto it = windows_.begin(); it != windows_.end(); ++it) {
    it->on_current_workspace = OnCurrentDesktop(it.key());
  }
  emit CurrentWorkspaceChanged();
}

bool XcbWindowTracker::OnCurrentDesktop(xcb_window_t window) const {
  const uint32_t desktop = desktops_.value(window, kAllDesktops);
  return !has_workspaces_ || desktop == kAllDesktops
    || desktop == current_desktop_;
}

bool XcbWindowTracker::ReadWindow(xcb_window_t window, WindowInfo* info) {
  auto get = [this, window](xcb_atom_t property, xcb_atom_t type,
      uint32_t length) {
    return xcb_get_property(conn_, 0, window, property, type, 0, length);
  };

  // Issue every request up front; collect the replies afterwards.
  const auto type_cookie =
    get(atoms_->net_wm_window_type, XCB_ATOM_ATOM, 32);
  const auto state_cookie = get(atoms_->net_wm_state, XCB_ATOM_ATOM, 32);
  const auto transient_cookie =
    get(XCB_ATOM_WM_TRANSIENT_FOR, XCB_ATOM_WINDOW, 1);
  const auto pid_cookie = get(atoms_->net_wm_pid, XCB_ATOM_CARDINAL, 1);
  const auto desktop_cookie =
    get(atoms_->net_wm_desktop, XCB_ATOM_CARDINAL, 1);
  const auto class_cookie = get(XCB_ATOM_WM_CLASS, XCB_ATOM_STRING, 256);
  const auto gtk_id_cookie =
    get(atoms_->gtk_application_id, atoms_->utf8_string, 256);
  const auto net_name_cookie =
    get(atoms_->net_wm_name, atoms_->utf8_string, 1024);
  const auto name_cookie = get(XCB_ATOM_WM_NAME, XCB_ATOM_ANY, 1024);
  const auto hints_cookie = get(XCB_ATOM_WM_HINTS, XCB_ATOM_WM_HINTS, 9);

  auto reply = [this](xcb_get_property_cookie_t cookie) {
    return XcbReply<xcb_get_property_reply_t>(
      xcb_get_property_reply(conn_, cookie, nullptr));
  };
  auto atoms_of = [](const XcbReply<xcb_get_property_reply_t>& r) {
    QList<xcb_atom_t> list;
    if (r && r->format == 32) {
      const auto* data = static_cast<const xcb_atom_t*>(
        xcb_get_property_value(r.get()));
      const int count = xcb_get_property_value_length(r.get()) / 4;
      list = QList<xcb_atom_t>(data, data + count);
    }
    return list;
  };
  auto text_of = [](const XcbReply<xcb_get_property_reply_t>& r) {
    if (!r || r->format != 8) {
      return QByteArray();
    }
    return QByteArray(static_cast<const char*>(xcb_get_property_value(r.get())),
      xcb_get_property_value_length(r.get()));
  };

  const QList<xcb_atom_t> types = atoms_of(reply(type_cookie));
  const QList<xcb_atom_t> states = atoms_of(reply(state_cookie));
  const auto transient = reply(transient_cookie);
  const auto pid = reply(pid_cookie);
  const auto desktop = reply(desktop_cookie);
  const QByteArray wm_class = text_of(reply(class_cookie));
  const QByteArray gtk_id = text_of(reply(gtk_id_cookie));
  const QByteArray net_name = text_of(reply(net_name_cookie));
  const QByteArray name = text_of(reply(name_cookie));
  const auto hints = reply(hints_cookie);

  const bool is_transient = transient
    && xcb_get_property_value_length(transient.get()) >= 4;
  const bool normal = types.isEmpty()
    ? !is_transient
    : types.contains(atoms_->net_wm_window_type_normal)
      || (types.contains(atoms_->net_wm_window_type_dialog) && !is_transient);
  if (!normal || states.contains(atoms_->net_wm_state_skip_taskbar)) {
    return false;
  }

  info->pid = (pid && xcb_get_property_value_length(pid.get()) >= 4)
    ? *static_cast<uint32_t*>(xcb_get_property_value(pid.get())) : 0;
  if (info->pid == static_cast<quint32>(getpid())) {
    return false;
  }

  info->id = window;
  info->app_ids.clear();
  if (!gtk_id.isEmpty()) {
    info->app_ids << QString::fromUtf8(gtk_id);
  }
  // WM_CLASS is "instance\0class\0"; the class is the better match.
  const QList<QByteArray> class_parts = wm_class.split('\0');
  if (class_parts.size() >= 2 && !class_parts[1].isEmpty()) {
    info->app_ids << QString::fromLocal8Bit(class_parts[1]);
  }
  if (!class_parts.isEmpty() && !class_parts[0].isEmpty()) {
    info->app_ids << QString::fromLocal8Bit(class_parts[0]);
  }
  info->app_ids.removeDuplicates();

  info->title = net_name.isEmpty() ? QString::fromLocal8Bit(name)
                                   : QString::fromUtf8(net_name);
  info->minimized = states.contains(atoms_->net_wm_state_hidden);

  bool urgent = false;
  if (hints && xcb_get_property_value_length(hints.get()) >= 4) {
    urgent = *static_cast<uint32_t*>(xcb_get_property_value(hints.get()))
      & kWmHintsUrgency;
  }
  info->demands_attention =
    urgent || states.contains(atoms_->net_wm_state_demands_attention);
  info->active = window == active_;
  desktops_.insert(window,
    desktop && xcb_get_property_value_length(desktop.get()) >= 4
      ? *static_cast<uint32_t*>(xcb_get_property_value(desktop.get()))
      : kAllDesktops);
  info->on_current_workspace = OnCurrentDesktop(window);
  return true;
}

void XcbWindowTracker::UpdateWindow(xcb_window_t window) {
  WindowInfo info;
  if (ReadWindow(window, &info)) {
    windows_.insert(window, info);
    emit WindowUpdated(info);
  } else if (windows_.remove(window) > 0) {
    emit WindowRemoved(window);
  }
}

void XcbWindowTracker::SendRootMessage(xcb_window_t window, xcb_atom_t type,
    uint32_t d0, uint32_t d1, uint32_t d2) {
  xcb_client_message_event_t event = {};
  event.response_type = XCB_CLIENT_MESSAGE;
  event.format = 32;
  event.window = window;
  event.type = type;
  event.data.data32[0] = d0;
  event.data.data32[1] = d1;
  event.data.data32[2] = d2;
  xcb_send_event(conn_, 0, root_,
    XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT | XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    reinterpret_cast<const char*>(&event));
  xcb_flush(conn_);
}

void XcbWindowTracker::Activate(WindowId id) {
  if (conn_ == nullptr) {
    return;
  }
  SendRootMessage(static_cast<xcb_window_t>(id), atoms_->net_active_window,
    kSourcePager, XCB_CURRENT_TIME, active_);
}

void XcbWindowTracker::Minimize(WindowId id) {
  if (conn_ == nullptr) {
    return;
  }
  SendRootMessage(static_cast<xcb_window_t>(id), atoms_->wm_change_state,
    kIconicState);
}

void XcbWindowTracker::Close(WindowId id) {
  if (conn_ == nullptr) {
    return;
  }
  SendRootMessage(static_cast<xcb_window_t>(id), atoms_->net_close_window,
    XCB_CURRENT_TIME, kSourcePager);
}

namespace {

/// Turns a ZPixmap image of the given depth into a QImage it owns.
QImage ImageFromZPixmap(const xcb_get_image_reply_t* reply, int width,
    int height) {
  const uint8_t depth = reply->depth;
  if (depth != 24 && depth != 32) {
    return {};
  }
  const int length = xcb_get_image_data_length(reply);
  if (length < width * height * 4) {
    return {};
  }
  // 24 and 32 bit ZPixmaps are 32 bits a pixel with no row padding.
  const QImage view(xcb_get_image_data(reply), width, height, width * 4,
    depth == 32 ? QImage::Format_ARGB32_Premultiplied : QImage::Format_RGB32);
  return view.copy();
}

}  // namespace

void XcbWindowTracker::RequestCapture(WindowId id, const QSize& max_size) {
  QImage image;
  const auto window = static_cast<xcb_window_t>(id);
  if (conn_ != nullptr && windows_.contains(window)) {
    xcb_get_geometry_reply_t* geometry = xcb_get_geometry_reply(conn_,
      xcb_get_geometry(conn_, window), nullptr);
    if (geometry != nullptr && geometry->width > 0 && geometry->height > 0) {
      const int width = geometry->width;
      const int height = geometry->height;

      // A compositing manager keeps the whole window in an offscreen
      // pixmap, even where other windows cover it. Without one, read the
      // window itself: covered parts then come out as whatever is on top.
      xcb_drawable_t drawable = window;
      xcb_pixmap_t pixmap = xcb_generate_id(conn_);
      xcb_generic_error_t* error = xcb_request_check(conn_,
        xcb_composite_name_window_pixmap_checked(conn_, window, pixmap));
      if (error == nullptr) {
        drawable = pixmap;
      } else {
        free(error);
        pixmap = XCB_PIXMAP_NONE;
      }

      xcb_get_image_reply_t* reply = xcb_get_image_reply(conn_,
        xcb_get_image(conn_, XCB_IMAGE_FORMAT_Z_PIXMAP, drawable, 0, 0,
          width, height, ~0u), nullptr);
      if (reply != nullptr) {
        image = ImageFromZPixmap(reply, width, height);
        free(reply);
      }
      if (pixmap != XCB_PIXMAP_NONE) {
        xcb_free_pixmap(conn_, pixmap);
      }
    }
    free(geometry);
  }

  if (!image.isNull() && max_size.isValid()) {
    image = image.scaled(max_size, Qt::KeepAspectRatio,
      Qt::SmoothTransformation);
  }
  QTimer::singleShot(0, this, [this, id, image]() { emit Captured(id, image); });
}

}  // namespace dock
