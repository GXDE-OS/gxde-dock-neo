// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/window_thumbnail.h"

#include <QPainter>
#include <QQuickWindow>

namespace dock {
namespace {

constexpr int kRefreshMs = 1000;

}  // namespace

WindowTracker* WindowThumbnail::tracker_ = nullptr;

void WindowThumbnail::SetTracker(WindowTracker* tracker) {
  tracker_ = tracker;
}

WindowThumbnail::WindowThumbnail(QQuickItem* parent)
    : QQuickPaintedItem(parent) {
  setAntialiasing(true);
  refresh_.setInterval(kRefreshMs);
  connect(&refresh_, &QTimer::timeout, this, &WindowThumbnail::Request);
  if (tracker_ != nullptr) {
    connect(tracker_, &WindowTracker::Captured, this,
      &WindowThumbnail::OnCaptured);
  }
}

void WindowThumbnail::SetWindowId(qulonglong id) {
  if (window_id_ == id) {
    return;
  }
  window_id_ = id;
  pending_ = false;
  if (!image_.isNull()) {
    image_ = {};
    emit HasImageChanged();
    update();
  }
  emit WindowIdChanged();
  Request();
}

QSizeF WindowThumbnail::PaintedSize() const {
  if (image_.isNull()) {
    return {};
  }
  const qreal ratio = image_.devicePixelRatio();
  QSizeF size = image_.size().toSizeF() / ratio;
  return size.scaled(size.boundedTo(QSizeF(width(), height())),
    Qt::KeepAspectRatio);
}

void WindowThumbnail::paint(QPainter* painter) {
  if (image_.isNull()) {
    return;
  }
  const QSizeF size = PaintedSize();
  const QRectF target((width() - size.width()) / 2,
    (height() - size.height()) / 2, size.width(), size.height());
  painter->setRenderHint(QPainter::SmoothPixmapTransform);
  painter->drawImage(target, image_);
}

void WindowThumbnail::itemChange(ItemChange change,
    const ItemChangeData& data) {
  QQuickPaintedItem::itemChange(change, data);
  if (change == ItemSceneChange) {
    // A preview's window exists long before it shows, and the items in it
    // count as visible all along: follow the window itself.
    disconnect(window_visible_);
    if (data.window != nullptr) {
      window_visible_ = connect(data.window, &QWindow::visibleChanged, this,
        &WindowThumbnail::UpdateRefresh);
    }
  }
  if (change == ItemVisibleHasChanged || change == ItemSceneChange) {
    UpdateRefresh();
  }
}

bool WindowThumbnail::Showing() const {
  return isVisible() && window() != nullptr && window()->isVisible();
}

void WindowThumbnail::UpdateRefresh() {
  if (Showing()) {
    Request();
    refresh_.start();
  } else {
    refresh_.stop();
  }
}

void WindowThumbnail::geometryChange(const QRectF& new_geometry,
    const QRectF& old_geometry) {
  QQuickPaintedItem::geometryChange(new_geometry, old_geometry);
  if (new_geometry.size() != old_geometry.size()) {
    Request();
  }
}

void WindowThumbnail::Request() {
  if (tracker_ == nullptr || window_id_ == 0 || pending_ || !Showing() ||
      width() <= 0 || height() <= 0) {
    return;
  }
  pending_ = true;
  const qreal ratio = window()->devicePixelRatio();
  tracker_->RequestCapture(window_id_,
    QSize(qRound(width() * ratio), qRound(height() * ratio)));
}

void WindowThumbnail::OnCaptured(WindowId id, const QImage& image) {
  if (id != window_id_) {
    return;
  }
  pending_ = false;
  // A failed refresh keeps the last good picture.
  if (image.isNull() && !image_.isNull()) {
    return;
  }
  image_ = image;
  if (window() != nullptr) {
    image_.setDevicePixelRatio(window()->devicePixelRatio());
  }
  // Also when it had one: the painted size may differ.
  emit HasImageChanged();
  update();
}

}  // namespace dock
