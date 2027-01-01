// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/window_tracker/ext_window_capture.h"

#include <sys/mman.h>
#include <unistd.h>

#include <cstring>

#include <QGuiApplication>
#include <QPointer>
#include <QTimer>
#include <QtWaylandClient/QWaylandClientExtension>
#include <wayland-client.h>

#include "absl/log/log.h"
#include "qwayland-ext-foreign-toplevel-list-v1.h"
#include "qwayland-ext-image-capture-source-v1.h"
#include "qwayland-ext-image-copy-capture-v1.h"
#include "wayland-ext-image-capture-source-v1-client-protocol.h"

namespace dock {

/// One entry of ext-foreign-toplevel-list.
class ExtToplevel : public QtWayland::ext_foreign_toplevel_handle_v1 {
 public:
  explicit ExtToplevel(struct ::ext_foreign_toplevel_handle_v1* handle)
      : QtWayland::ext_foreign_toplevel_handle_v1(handle) {}
  ~ExtToplevel() override { destroy(); }

  QString app_id;
  QString title;
  bool closed = false;

 protected:
  void ext_foreign_toplevel_handle_v1_title(const QString& value) override {
    title = value;
  }
  void ext_foreign_toplevel_handle_v1_app_id(const QString& value) override {
    app_id = value;
  }
  void ext_foreign_toplevel_handle_v1_closed() override { closed = true; }
};

class ExtToplevelList
    : public QWaylandClientExtensionTemplate<ExtToplevelList>,
      public QtWayland::ext_foreign_toplevel_list_v1 {
  Q_OBJECT

 public:
  ExtToplevelList() : QWaylandClientExtensionTemplate<ExtToplevelList>(1) {}

 signals:
  void ToplevelCreated(struct ::ext_foreign_toplevel_handle_v1* handle);

 protected:
  void ext_foreign_toplevel_list_v1_toplevel(
      struct ::ext_foreign_toplevel_handle_v1* handle) override {
    emit ToplevelCreated(handle);
  }
};

class ExtSourceManager
    : public QWaylandClientExtensionTemplate<ExtSourceManager,
        &QtWayland::ext_foreign_toplevel_image_capture_source_manager_v1::
          destroy>,
      public QtWayland::ext_foreign_toplevel_image_capture_source_manager_v1 {
  Q_OBJECT

 public:
  ExtSourceManager() : QWaylandClientExtensionTemplate(1) {}
};

class ExtCopyManager
    : public QWaylandClientExtensionTemplate<ExtCopyManager,
        &QtWayland::ext_image_copy_capture_manager_v1::destroy>,
      public QtWayland::ext_image_copy_capture_manager_v1 {
  Q_OBJECT

 public:
  ExtCopyManager() : QWaylandClientExtensionTemplate(1) {}
};

namespace {

constexpr int kTimeoutMs = 2000;

/// wl_shm formats a QImage can hold as they are, best first.
QImage::Format ImageFormat(uint32_t shm_format) {
  switch (shm_format) {
    case WL_SHM_FORMAT_XRGB8888:
      return QImage::Format_RGB32;
    case WL_SHM_FORMAT_ARGB8888:
      return QImage::Format_ARGB32_Premultiplied;
    case WL_SHM_FORMAT_XBGR8888:
      return QImage::Format_RGBX8888;
    case WL_SHM_FORMAT_ABGR8888:
      return QImage::Format_RGBA8888_Premultiplied;
    default:
      return QImage::Format_Invalid;
  }
}

/**
 * @brief A shared-memory buffer for frames of one size and format. Kept
 *        after use: a preview refreshes its windows every second, at the
 *        same size, and a new memfd each time would be waste.
 */
struct ShmBuffer {
  int width = 0;
  int height = 0;
  uint32_t format = 0;
  void* data = nullptr;
  size_t size = 0;
  wl_buffer* buffer = nullptr;

  ~ShmBuffer() {
    if (buffer != nullptr) {
      wl_buffer_destroy(buffer);
    }
    if (data != nullptr) {
      munmap(data, size);
    }
  }
};

// Buffers no capture is using. A few previews' worth; older ones go.
constexpr int kSpareBuffers = 6;
QList<ShmBuffer*> spare_buffers;

ShmBuffer* TakeBuffer(wl_shm* shm, int width, int height, uint32_t format) {
  for (int i = 0; i < spare_buffers.size(); ++i) {
    ShmBuffer* buffer = spare_buffers.at(i);
    if (buffer->width == width && buffer->height == height &&
        buffer->format == format) {
      return spare_buffers.takeAt(i);
    }
  }
  auto* buffer = new ShmBuffer();
  buffer->width = width;
  buffer->height = height;
  buffer->format = format;
  const int stride = width * 4;
  buffer->size = static_cast<size_t>(stride) * height;
  const int fd = memfd_create("gxde-dock-capture", MFD_CLOEXEC);
  if (fd < 0) {
    delete buffer;
    return nullptr;
  }
  if (ftruncate(fd, static_cast<off_t>(buffer->size)) == 0) {
    void* data = mmap(nullptr, buffer->size, PROT_READ | PROT_WRITE,
      MAP_SHARED, fd, 0);
    if (data != MAP_FAILED) {
      buffer->data = data;
      wl_shm_pool* pool = wl_shm_create_pool(shm, fd,
        static_cast<int>(buffer->size));
      buffer->buffer = wl_shm_pool_create_buffer(pool, 0, width, height,
        stride, format);
      wl_shm_pool_destroy(pool);
    }
  }
  close(fd);
  if (buffer->buffer == nullptr) {
    delete buffer;
    return nullptr;
  }
  return buffer;
}

void ReturnBuffer(ShmBuffer* buffer) {
  spare_buffers.prepend(buffer);
  while (spare_buffers.size() > kSpareBuffers) {
    delete spare_buffers.takeLast();
  }
}

/**
 * @brief Takes one frame of one window into shared memory, then destroys
 *        every protocol object it made and itself.
 */
class CaptureJob : public QObject,
    public QtWayland::ext_image_copy_capture_session_v1 {
 public:
  CaptureJob(struct ::ext_image_capture_source_v1* source,
      struct ::ext_image_copy_capture_session_v1* session, wl_shm* shm,
      const QSize& max_size, ExtWindowCapture::Callback done)
      : QtWayland::ext_image_copy_capture_session_v1(session),
        source_(source), shm_(shm), max_size_(max_size),
        done_(std::move(done)) {
    QTimer::singleShot(kTimeoutMs, this, [this]() { Finish({}); });
  }

  ~CaptureJob() override {
    delete frame_;
    destroy();
    ext_image_capture_source_v1_destroy(source_);
    // Once the frame is gone the compositor no longer writes into it.
    if (buffer_ != nullptr) {
      ReturnBuffer(buffer_);
    }
  }

  void OnFrameReady() {
    const QImage view(static_cast<const uchar*>(buffer_->data), width_, height_,
      width_ * 4, ImageFormat(format_));
    QImage image = view.copy();
    if (max_size_.isValid()) {
      image = image.scaled(max_size_, Qt::KeepAspectRatio,
        Qt::SmoothTransformation);
    }
    Finish(image);
  }

  void Finish(const QImage& image) {
    if (finished_) {
      return;
    }
    finished_ = true;
    if (done_) {
      done_(image);
    }
    deleteLater();
  }

 protected:
  void ext_image_copy_capture_session_v1_buffer_size(uint32_t width,
      uint32_t height) override {
    width_ = static_cast<int>(width);
    height_ = static_cast<int>(height);
  }

  void ext_image_copy_capture_session_v1_shm_format(uint32_t format) override {
    // Keep the first format we can read; compositors list the best first.
    if (format_ == kNoFormat &&
        ImageFormat(format) != QImage::Format_Invalid) {
      format_ = format;
    }
  }

  void ext_image_copy_capture_session_v1_done() override {
    if (frame_ != nullptr || finished_) {
      return;
    }
    if (format_ == kNoFormat || width_ <= 0 || height_ <= 0) {
      Finish({});
      return;
    }
    buffer_ = TakeBuffer(shm_, width_, height_, format_);
    if (buffer_ == nullptr) {
      Finish({});
      return;
    }
    frame_ = new Frame(this, create_frame());
    frame_->attach_buffer(buffer_->buffer);
    frame_->damage_buffer(0, 0, width_, height_);
    frame_->capture();
  }

  void ext_image_copy_capture_session_v1_stopped() override { Finish({}); }

 private:
  static constexpr uint32_t kNoFormat = 0xffffffff;

  class Frame : public QtWayland::ext_image_copy_capture_frame_v1 {
   public:
    Frame(CaptureJob* job, struct ::ext_image_copy_capture_frame_v1* frame)
        : QtWayland::ext_image_copy_capture_frame_v1(frame), job_(job) {}
    ~Frame() override { destroy(); }

   protected:
    void ext_image_copy_capture_frame_v1_ready() override {
      job_->OnFrameReady();
    }
    void ext_image_copy_capture_frame_v1_failed(uint32_t) override {
      job_->Finish({});
    }

   private:
    CaptureJob* job_;
  };

  struct ::ext_image_capture_source_v1* source_;
  wl_shm* shm_;
  QSize max_size_;
  ExtWindowCapture::Callback done_;

  int width_ = 0;
  int height_ = 0;
  uint32_t format_ = kNoFormat;
  ShmBuffer* buffer_ = nullptr;
  Frame* frame_ = nullptr;
  bool finished_ = false;
};

}  // namespace

ExtWindowCapture::ExtWindowCapture(QObject* parent)
    : QObject(parent),
      list_(new ExtToplevelList()),
      sources_(new ExtSourceManager()),
      copies_(new ExtCopyManager()) {
  list_->setParent(this);
  sources_->setParent(this);
  copies_->setParent(this);

  connect(list_, &ExtToplevelList::ToplevelCreated, this,
    [this](struct ::ext_foreign_toplevel_handle_v1* handle) {
      // Closed entries are dropped here rather than on their event, so
      // the list never changes under a running search.
      toplevels_.removeIf([](ExtToplevel* toplevel) {
        if (toplevel->closed) {
          delete toplevel;
          return true;
        }
        return false;
      });
      toplevels_.append(new ExtToplevel(handle));
    });
  for (QWaylandClientExtension* extension :
       {static_cast<QWaylandClientExtension*>(list_),
        static_cast<QWaylandClientExtension*>(sources_),
        static_cast<QWaylandClientExtension*>(copies_)}) {
    connect(extension, &QWaylandClientExtension::activeChanged, this,
      &ExtWindowCapture::AvailableChanged);
  }

  // wl_shm has no Qt wrapper we may use; bind it from our own registry.
  auto* wayland =
    qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
  if (wayland != nullptr && wayland->display() != nullptr) {
    static const wl_registry_listener kListener = {
      &ExtWindowCapture::OnGlobal, &ExtWindowCapture::OnGlobalRemove};
    registry_ = wl_display_get_registry(wayland->display());
    wl_registry_add_listener(registry_, &kListener, this);
  }
}

ExtWindowCapture::~ExtWindowCapture() {
  qDeleteAll(toplevels_);
  if (shm_ != nullptr) {
    wl_shm_destroy(shm_);
  }
  if (registry_ != nullptr) {
    wl_registry_destroy(registry_);
  }
}

void ExtWindowCapture::OnGlobal(void* data, wl_registry* registry,
    uint32_t name, const char* interface, uint32_t) {
  auto* self = static_cast<ExtWindowCapture*>(data);
  if (self->shm_ == nullptr && strcmp(interface, wl_shm_interface.name) == 0) {
    self->shm_ = static_cast<wl_shm*>(
      wl_registry_bind(registry, name, &wl_shm_interface, 1));
    emit self->AvailableChanged();
  }
}

void ExtWindowCapture::OnGlobalRemove(void*, wl_registry*, uint32_t) {}

bool ExtWindowCapture::Available() const {
  return shm_ != nullptr && list_->isActive() && sources_->isActive() &&
         copies_->isActive();
}

ExtToplevel* ExtWindowCapture::FindToplevel(const QString& app_id,
    const QString& title, int rank) const {
  // Exact match first; the title may have changed since the tracker saw
  // it, so fall back to the app id alone.
  for (const bool match_title : {true, false}) {
    ExtToplevel* last = nullptr;
    int seen = 0;
    for (ExtToplevel* toplevel : toplevels_) {
      if (toplevel->closed || toplevel->app_id != app_id ||
          (match_title && toplevel->title != title)) {
        continue;
      }
      last = toplevel;
      if (seen++ == rank) {
        return toplevel;
      }
    }
    if (last != nullptr) {
      return last;
    }
  }
  return nullptr;
}

void ExtWindowCapture::Capture(const QString& app_id, const QString& title,
    int rank, const QSize& max_size, Callback done) {
  ExtToplevel* toplevel =
    Available() ? FindToplevel(app_id, title, rank) : nullptr;
  if (toplevel == nullptr) {
    QTimer::singleShot(0, this, [done]() { done({}); });
    return;
  }
  struct ::ext_image_capture_source_v1* source =
    sources_->create_source(toplevel->object());
  // Options 0: leave the cursor out.
  struct ::ext_image_copy_capture_session_v1* session =
    copies_->create_session(source, 0);
  auto* job = new CaptureJob(source, session, shm_, max_size,
    std::move(done));
  job->setParent(this);
}

}  // namespace dock

#include "ext_window_capture.moc"
