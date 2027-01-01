// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/window_tracker/kywc_window_tracker.h"

#include <unistd.h>

#include <QPointer>
#include <QSet>
#include <QtWaylandClient/QWaylandClientExtension>

#include "qwayland-kywc-toplevel-v1.h"
#include "qwayland-kywc-workspace-v1.h"
#include "src/dock/window_tracker/ext_window_capture.h"

namespace dock {

/// One window. Collects events until "done" commits them.
class KywcToplevel : public QObject, public QtWayland::kywc_toplevel_v1 {
  Q_OBJECT

 public:
  KywcToplevel(WindowId id, struct ::kywc_toplevel_v1* handle,
      const QString& uuid, QObject* parent)
      : QObject(parent), QtWayland::kywc_toplevel_v1(handle) {
    info_.id = id;
    info_.uuid = uuid;
  }
  ~KywcToplevel() override { destroy(); }

  const WindowInfo& Info() const { return info_; }
  const QSet<QString>& Workspaces() const { return workspaces_; }
  bool SkipsTaskbar() const { return skips_taskbar_; }

 signals:
  void Done(dock::KywcToplevel* self);
  void Closed(dock::KywcToplevel* self);

 protected:
  void kywc_toplevel_v1_title(const QString& title) override {
    info_.title = title;
  }
  void kywc_toplevel_v1_app_id(const QString& app_id) override {
    info_.app_ids = QStringList{app_id};
  }
  void kywc_toplevel_v1_pid(uint32_t pid) override { info_.pid = pid; }
  void kywc_toplevel_v1_capabilities(uint32_t flags) override {
    skips_taskbar_ = flags & capability_skip_taskbar;
  }
  void kywc_toplevel_v1_state(uint32_t state) override {
    info_.active = state & state_activated;
    info_.minimized = state & state_minimized;
  }
  void kywc_toplevel_v1_workspace_enter(const QString& uuid) override {
    workspaces_.insert(uuid);
  }
  void kywc_toplevel_v1_workspace_leave(const QString& uuid) override {
    workspaces_.remove(uuid);
  }
  void kywc_toplevel_v1_done() override { emit Done(this); }
  void kywc_toplevel_v1_closed() override { emit Closed(this); }

 private:
  WindowInfo info_;
  QSet<QString> workspaces_;
  bool skips_taskbar_ = false;
};

class KywcToplevelManager
    : public QWaylandClientExtensionTemplate<KywcToplevelManager>,
      public QtWayland::kywc_toplevel_manager_v1 {
  Q_OBJECT

 public:
  KywcToplevelManager() : QWaylandClientExtensionTemplate(1) {}
  ~KywcToplevelManager() override {
    if (isActive()) {
      stop();
    }
  }
  /// Binds the global now, if there is one, rather than from the event loop.
  void Bind() { initialize(); }

 signals:
  void ToplevelCreated(struct ::kywc_toplevel_v1* handle,
    const QString& uuid);

 protected:
  void kywc_toplevel_manager_v1_toplevel(struct ::kywc_toplevel_v1* handle,
      const QString& uuid) override {
    emit ToplevelCreated(handle, uuid);
  }
};

class KywcWorkspace : public QObject, public QtWayland::kywc_workspace_v1 {
  Q_OBJECT

 public:
  KywcWorkspace(struct ::kywc_workspace_v1* handle, QObject* parent)
      : QObject(parent), QtWayland::kywc_workspace_v1(handle) {}
  ~KywcWorkspace() override { destroy(); }

 signals:
  void Activated();

 protected:
  void kywc_workspace_v1_activated() override { emit Activated(); }
  void kywc_workspace_v1_removed() override { deleteLater(); }
};

class KywcWorkspaceManager
    : public QWaylandClientExtensionTemplate<KywcWorkspaceManager>,
      public QtWayland::kywc_workspace_manager_v1 {
  Q_OBJECT

 public:
  KywcWorkspaceManager() : QWaylandClientExtensionTemplate(1) {}
  ~KywcWorkspaceManager() override {
    if (isActive()) {
      stop();
    }
  }
  void Bind() { initialize(); }
  const QString& Current() const { return current_; }

 signals:
  void Done();

 protected:
  void kywc_workspace_manager_v1_workspace(
      struct ::kywc_workspace_v1* handle, const QString& uuid) override {
    auto* workspace = new KywcWorkspace(handle, this);
    connect(workspace, &KywcWorkspace::Activated, this,
      [this, uuid]() { current_ = uuid; });
  }
  void kywc_workspace_manager_v1_done() override { emit Done(); }

 private:
  QString current_;
};

KywcWindowTracker::KywcWindowTracker(QObject* parent)
    : WindowTracker(parent),
      workspaces_(new KywcWorkspaceManager()),
      manager_(new KywcToplevelManager()) {
  workspaces_->setParent(this);
  manager_->setParent(this);
  connect(workspaces_, &KywcWorkspaceManager::Done, this,
    &KywcWindowTracker::OnWorkspacesDone);
  connect(manager_, &KywcToplevelManager::ToplevelCreated, this,
    [this](struct ::kywc_toplevel_v1* handle, const QString& uuid) {
      auto* toplevel = new KywcToplevel(next_id_++, handle, uuid, this);
      toplevels_.insert(toplevel->Info().id, toplevel);
      connect(toplevel, &KywcToplevel::Done, this,
        &KywcWindowTracker::OnToplevelDone);
      connect(toplevel, &KywcToplevel::Closed, this,
        &KywcWindowTracker::OnToplevelClosed);
    });

  manager_->Bind();
  if (!manager_->isActive()) {
    return;
  }
  workspaces_->Bind();
  capture_ = new ExtWindowCapture(this);
  connect(capture_, &ExtWindowCapture::AvailableChanged, this,
    &WindowTracker::CanCaptureChanged);
}

KywcWindowTracker::~KywcWindowTracker() {
  qDeleteAll(toplevels_);
}

bool KywcWindowTracker::Available() const { return manager_->isActive(); }

QList<WindowInfo> KywcWindowTracker::Windows() const {
  return windows_.values();
}

bool KywcWindowTracker::OnCurrentWorkspace(
    const KywcToplevel& toplevel) const {
  return current_workspace_.isEmpty() || toplevel.Workspaces().isEmpty()
    || toplevel.Workspaces().contains(current_workspace_);
}

void KywcWindowTracker::OnToplevelDone(KywcToplevel* toplevel) {
  WindowInfo info = toplevel->Info();
  if (toplevel->SkipsTaskbar()
      || info.pid == static_cast<quint32>(getpid())) {
    if (windows_.remove(info.id) > 0) {
      emit WindowRemoved(info.id);
    }
    return;
  }
  info.on_current_workspace = OnCurrentWorkspace(*toplevel);
  // Also sent for every step of a window being moved or resized, which is
  // nothing to the dock.
  const auto known = windows_.constFind(info.id);
  if (known != windows_.constEnd() && *known == info) {
    return;
  }
  windows_.insert(info.id, info);
  emit WindowUpdated(info);
}

void KywcWindowTracker::OnToplevelClosed(KywcToplevel* toplevel) {
  const WindowId id = toplevel->Info().id;
  toplevels_.remove(id);
  if (windows_.remove(id) > 0) {
    emit WindowRemoved(id);
  }
  toplevel->deleteLater();
}

void KywcWindowTracker::OnWorkspacesDone() {
  if (workspaces_->Current() == current_workspace_) {
    return;
  }
  current_workspace_ = workspaces_->Current();
  for (WindowInfo& info : windows_) {
    info.on_current_workspace = OnCurrentWorkspace(*toplevels_.value(info.id));
  }
  emit CurrentWorkspaceChanged();
}

void KywcWindowTracker::Activate(WindowId id) {
  if (KywcToplevel* toplevel = toplevels_.value(id)) {
    if (toplevel->Info().minimized) {
      toplevel->unset_minimized();
    }
    toplevel->activate();
  }
}

void KywcWindowTracker::Minimize(WindowId id) {
  if (KywcToplevel* toplevel = toplevels_.value(id)) {
    toplevel->set_minimized();
  }
}

void KywcWindowTracker::Close(WindowId id) {
  if (KywcToplevel* toplevel = toplevels_.value(id)) {
    toplevel->close();
  }
}

bool KywcWindowTracker::CanCapture() const {
  return capture_ != nullptr && capture_->Available();
}

void KywcWindowTracker::RequestCapture(WindowId id, const QSize& max_size) {
  const auto it = windows_.constFind(id);
  if (capture_ == nullptr || it == windows_.constEnd()) {
    WindowTracker::RequestCapture(id, max_size);
    return;
  }
  const QString app_id = it->app_ids.value(0);
  // Rank among windows that look the same, in the order of our ids.
  int rank = 0;
  for (const WindowInfo& other : windows_) {
    if (other.id < id && other.app_ids.value(0) == app_id
        && other.title == it->title) {
      ++rank;
    }
  }
  capture_->Capture(app_id, it->title, rank, max_size,
    [self = QPointer<KywcWindowTracker>(this), id](const QImage& image) {
      if (self) {
        emit self->Captured(id, image);
      }
    });
}

}  // namespace dock

#include "kywc_window_tracker.moc"
