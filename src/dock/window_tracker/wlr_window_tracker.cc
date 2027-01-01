// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/window_tracker/wlr_window_tracker.h"

#include <QGuiApplication>
#include <QPointer>

#include "absl/log/log.h"
#include "src/dock/window_tracker/ext_window_capture.h"

namespace dock {

/// One foreign toplevel. Collects events until "done" commits them.
class WlrToplevel : public QObject,
    public QtWayland::zwlr_foreign_toplevel_handle_v1 {
  Q_OBJECT

 public:
  WlrToplevel(WindowId id, struct ::zwlr_foreign_toplevel_handle_v1* handle,
      QObject* parent)
      : QObject(parent), QtWayland::zwlr_foreign_toplevel_handle_v1(handle) {
    info_.id = id;
  }
  ~WlrToplevel() override { destroy(); }

  const WindowInfo& Info() const { return info_; }
  /// Child windows (dialogs) stay off the taskbar.
  bool HasParent() const { return has_parent_; }

 signals:
  void Done(dock::WlrToplevel* self);
  void Closed(dock::WlrToplevel* self);

 protected:
  void zwlr_foreign_toplevel_handle_v1_title(const QString& title) override {
    info_.title = title;
  }

  void zwlr_foreign_toplevel_handle_v1_app_id(const QString& app_id) override {
    info_.app_ids = QStringList{app_id};
  }

  void zwlr_foreign_toplevel_handle_v1_state(wl_array* state) override {
    info_.active = false;
    info_.minimized = false;
    const auto* states = static_cast<const uint32_t*>(state->data);
    const size_t count = state->size / sizeof(uint32_t);
    for (size_t i = 0; i < count; ++i) {
      if (states[i] == state_activated) {
        info_.active = true;
      } else if (states[i] == state_minimized) {
        info_.minimized = true;
      }
    }
  }

  void zwlr_foreign_toplevel_handle_v1_parent(
      struct ::zwlr_foreign_toplevel_handle_v1* parent) override {
    has_parent_ = parent != nullptr;
  }

  void zwlr_foreign_toplevel_handle_v1_done() override { emit Done(this); }

  void zwlr_foreign_toplevel_handle_v1_closed() override { emit Closed(this); }

 private:
  WindowInfo info_;
  bool has_parent_ = false;
};

WlrToplevelManager::WlrToplevelManager()
    : QWaylandClientExtensionTemplate<WlrToplevelManager>(3) {}

WlrToplevelManager::~WlrToplevelManager() {
  if (isActive()) {
    stop();
  }
}

void WlrToplevelManager::zwlr_foreign_toplevel_manager_v1_toplevel(
    struct ::zwlr_foreign_toplevel_handle_v1* handle) {
  emit ToplevelCreated(handle);
}

WlrWindowTracker::WlrWindowTracker(QObject* parent)
    : WindowTracker(parent),
      manager_(new WlrToplevelManager()),
      capture_(new ExtWindowCapture(this)) {
  manager_->setParent(this);
  connect(capture_, &ExtWindowCapture::AvailableChanged, this,
    &WindowTracker::CanCaptureChanged);
  connect(manager_, &WlrToplevelManager::ToplevelCreated, this,
    &WlrWindowTracker::OnToplevelCreated);
  connect(manager_, &WlrToplevelManager::activeChanged, this, [this]() {
    LOG(INFO) << "wlr-foreign-toplevel-management is "
              << (manager_->isActive() ? "bound." : "unavailable.");
  });
}

WlrWindowTracker::~WlrWindowTracker() {
  qDeleteAll(toplevels_);
}

QList<WindowInfo> WlrWindowTracker::Windows() const {
  return windows_.values();
}

void WlrWindowTracker::OnToplevelCreated(
    struct ::zwlr_foreign_toplevel_handle_v1* handle) {
  auto* toplevel = new WlrToplevel(next_id_++, handle, this);
  toplevels_.insert(toplevel->Info().id, toplevel);
  connect(toplevel, &WlrToplevel::Done, this,
    &WlrWindowTracker::OnToplevelDone);
  connect(toplevel, &WlrToplevel::Closed, this,
    &WlrWindowTracker::OnToplevelClosed);
}

void WlrWindowTracker::OnToplevelDone(WlrToplevel* toplevel) {
  const WindowInfo& info = toplevel->Info();
  if (toplevel->HasParent()) {
    if (windows_.remove(info.id) > 0) {
      emit WindowRemoved(info.id);
    }
    return;
  }
  windows_.insert(info.id, info);
  emit WindowUpdated(info);
}

void WlrWindowTracker::OnToplevelClosed(WlrToplevel* toplevel) {
  const WindowId id = toplevel->Info().id;
  toplevels_.remove(id);
  if (windows_.remove(id) > 0) {
    emit WindowRemoved(id);
  }
  toplevel->deleteLater();
}

void WlrWindowTracker::Activate(WindowId id) {
  WlrToplevel* toplevel = toplevels_.value(id);
  auto* wayland =
    qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
  if (toplevel == nullptr || wayland == nullptr || wayland->seat() == nullptr) {
    return;
  }
  if (toplevel->Info().minimized) {
    toplevel->unset_minimized();
  }
  toplevel->activate(wayland->seat());
}

void WlrWindowTracker::Minimize(WindowId id) {
  if (WlrToplevel* toplevel = toplevels_.value(id)) {
    toplevel->set_minimized();
  }
}

void WlrWindowTracker::Close(WindowId id) {
  if (WlrToplevel* toplevel = toplevels_.value(id)) {
    toplevel->close();
  }
}

bool WlrWindowTracker::CanCapture() const {
  return capture_->Available();
}

void WlrWindowTracker::RequestCapture(WindowId id, const QSize& max_size) {
  const auto it = windows_.constFind(id);
  if (it == windows_.constEnd()) {
    WindowTracker::RequestCapture(id, max_size);
    return;
  }
  const QString app_id = it->app_ids.value(0);
  // Rank among windows that look the same, in order of creation, which
  // is the order of our ids.
  int rank = 0;
  for (const WindowInfo& other : windows_) {
    if (other.id < id && other.app_ids.value(0) == app_id &&
        other.title == it->title) {
      ++rank;
    }
  }
  capture_->Capture(app_id, it->title, rank, max_size,
    [self = QPointer<WlrWindowTracker>(this), id](const QImage& image) {
      if (self) {
        emit self->Captured(id, image);
      }
    });
}

}  // namespace dock

#include "wlr_window_tracker.moc"
