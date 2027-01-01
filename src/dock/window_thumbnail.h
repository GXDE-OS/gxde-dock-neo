// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_WINDOW_THUMBNAIL_H_
#define SRC_DOCK_WINDOW_THUMBNAIL_H_

#include <QImage>
#include <QQuickPaintedItem>
#include <QTimer>

#include "src/dock/window_tracker/window_tracker.h"

namespace dock {

/**
 * @brief QML item showing a live picture of one window, fitted into the
 *        item and centred.
 *
 * @details The picture is refreshed about once a second while the item is
 *          visible. Until the first picture arrives, or when the window
 *          cannot be captured, hasImage is false and nothing is drawn.
 */
class WindowThumbnail : public QQuickPaintedItem {
  Q_OBJECT
  Q_PROPERTY(qulonglong windowId READ GetWindowId WRITE SetWindowId
    NOTIFY WindowIdChanged)
  Q_PROPERTY(bool hasImage READ HasImage NOTIFY HasImageChanged)
  /// Size of the picture as drawn, in item coordinates.
  Q_PROPERTY(QSizeF paintedSize READ PaintedSize NOTIFY HasImageChanged)

 public:
  explicit WindowThumbnail(QQuickItem* parent = nullptr);

  /// Set once, before QML creates any thumbnail.
  static void SetTracker(WindowTracker* tracker);

  qulonglong GetWindowId() const { return window_id_; }
  void SetWindowId(qulonglong id);
  bool HasImage() const { return !image_.isNull(); }
  QSizeF PaintedSize() const;

  void paint(QPainter* painter) override;

 signals:
  void WindowIdChanged();
  void HasImageChanged();

 protected:
  void itemChange(ItemChange change, const ItemChangeData& data) override;
  void geometryChange(const QRectF& new_geometry,
    const QRectF& old_geometry) override;

 private:
  void Request();
  // Whether the picture is on screen: the item and its window shown.
  bool Showing() const;
  void UpdateRefresh();
  void OnCaptured(WindowId id, const QImage& image);

  static WindowTracker* tracker_;

  qulonglong window_id_ = 0;
  QImage image_;
  QTimer refresh_;
  bool pending_ = false;
  QMetaObject::Connection window_visible_;
};

}  // namespace dock

#endif  // SRC_DOCK_WINDOW_THUMBNAIL_H_
