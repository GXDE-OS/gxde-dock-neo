// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_DEVICE_USAGE_H_
#define SRC_DOCK_DEVICE_USAGE_H_

#include <QObject>
#include <QStringList>
#include <QTimer>

namespace dock {

/// Whether the camera or the microphone is in use, and by which programs.
/// GXDE's device monitor service on the system bus says so; without it the
/// devices programs hold open are looked for under /proc every 2 seconds.
class DeviceUsage : public QObject {
  Q_OBJECT
  // Whether usage is followed.
  Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
  Q_PROPERTY(bool cameraInUse READ cameraInUse NOTIFY changed)
  Q_PROPERTY(bool microphoneInUse READ microphoneInUse NOTIFY changed)
  Q_PROPERTY(QStringList cameraUsers READ cameraUsers NOTIFY changed)
  Q_PROPERTY(QStringList microphoneUsers READ microphoneUsers NOTIFY changed)

 public:
  explicit DeviceUsage(QObject* parent = nullptr);

  bool active() const { return active_; }
  void setActive(bool active);

  bool cameraInUse() const { return camera_in_use_; }
  bool microphoneInUse() const { return microphone_in_use_; }
  QStringList cameraUsers() const { return camera_users_; }
  QStringList microphoneUsers() const { return microphone_users_; }

 signals:
  void activeChanged();
  void changed();

 private slots:
  void OnUsageChanged(bool camera, bool microphone, const QStringList& camera_users,
                      const QStringList& microphone_users);
  void OnOwnerChanged(const QString& name, const QString& old_owner,
                      const QString& new_owner);

 private:
  void AskService();
  void ScanProcesses();
  void Apply(bool camera, bool microphone, QStringList camera_users,
             QStringList microphone_users);

  bool active_ = false;
  bool connected_ = false;
  QTimer scan_timer_;

  bool camera_in_use_ = false;
  bool microphone_in_use_ = false;
  QStringList camera_users_;
  QStringList microphone_users_;
};

}  // namespace dock

#endif  // SRC_DOCK_DEVICE_USAGE_H_
