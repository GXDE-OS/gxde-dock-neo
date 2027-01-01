// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_WINDOW_TRACKER_EXT_WINDOW_CAPTURE_H_
#define SRC_DOCK_WINDOW_TRACKER_EXT_WINDOW_CAPTURE_H_

#include <functional>

#include <QImage>
#include <QList>
#include <QObject>
#include <QSize>
#include <QString>

struct wl_registry;
struct wl_shm;

namespace dock {

class ExtToplevelList;
class ExtToplevel;
class ExtSourceManager;
class ExtCopyManager;

/**
 * @brief Captures window contents with ext-image-copy-capture.
 *
 * @details Windows are named by ext-foreign-toplevel-list, which has no link
 *          to the wlr handles the tracker uses. A window is therefore found
 *          by app id and title; among equal ones, rank picks the n-th in
 *          order of creation, the order both lists share.
 */
class ExtWindowCapture : public QObject {
  Q_OBJECT

 public:
  using Callback = std::function<void(const QImage&)>;

  explicit ExtWindowCapture(QObject* parent = nullptr);
  ~ExtWindowCapture() override;

  bool Available() const;

  /// Calls done once, with a null image if the window cannot be captured.
  void Capture(const QString& app_id, const QString& title, int rank,
    const QSize& max_size, Callback done);

 signals:
  void AvailableChanged();

 private:
  static void OnGlobal(void* data, wl_registry* registry, uint32_t name,
    const char* interface, uint32_t version);
  static void OnGlobalRemove(void* data, wl_registry* registry,
    uint32_t name);

  ExtToplevel* FindToplevel(const QString& app_id, const QString& title,
    int rank) const;

  ExtToplevelList* list_ = nullptr;
  ExtSourceManager* sources_ = nullptr;
  ExtCopyManager* copies_ = nullptr;
  wl_registry* registry_ = nullptr;
  wl_shm* shm_ = nullptr;
  QList<ExtToplevel*> toplevels_;   // In order of creation.
};

}  // namespace dock

#endif  // SRC_DOCK_WINDOW_TRACKER_EXT_WINDOW_CAPTURE_H_
