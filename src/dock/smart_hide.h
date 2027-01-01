// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_SMART_HIDE_H_
#define SRC_DOCK_SMART_HIDE_H_

#include <QObject>
#include <QRect>
#include <QString>

class QDBusMessage;

namespace dock {

/**
 * @brief Whether the dock daemon asks the dock to hide in "Smart Hide".
 *
 * @details The daemon knows the windows and hides the dock while the active
 *          window overlaps it: it is told where the dock shows, and answers
 *          through its @c HideState. The daemon is asked only while
 *          @c active is set, so a dock that never hides leaves it alone.
 *          Without a daemon the dock never hides.
 */
class SmartHide : public QObject {
  Q_OBJECT
  Q_PROPERTY(bool active READ Active WRITE SetActive NOTIFY ActiveChanged)
  Q_PROPERTY(bool hide READ Hide NOTIFY HideChanged)

 public:
  explicit SmartHide(QObject* parent = nullptr);

  bool Active() const { return active_; }
  void SetActive(bool active);
  bool Hide() const { return hide_; }

  /// Tells the daemon where the shown dock is, in logical screen
  /// coordinates of a screen with @p ratio device pixels to one.
  Q_INVOKABLE void setDockRect(const QRect& rect, qreal ratio);

 signals:
  void ActiveChanged();
  void HideChanged();

 private slots:
  void OnPropertiesChanged(const QString& interface,
                           const QVariantMap& changed,
                           const QStringList& invalidated);

 private:
  void ReadHideState();
  void SendRect();
  void SetHide(bool hide);

  QString service_;
  QString path_;
  bool active_ = false;
  bool hide_ = false;
  QRect device_rect_;
};

}  // namespace dock

#endif  // SRC_DOCK_SMART_HIDE_H_
