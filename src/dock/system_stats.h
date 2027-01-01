// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_SYSTEM_STATS_H_
#define SRC_DOCK_SYSTEM_STATS_H_

#include <QElapsedTimer>
#include <QObject>
#include <QTimer>

namespace dock {

/// Processor, memory, network, battery and temperature figures, read from
/// /proc and /sys once a second while something shows them.
class SystemStats : public QObject {
  Q_OBJECT
  // Whether the figures are kept up to date.
  Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
  // Percentages.
  Q_PROPERTY(int cpu READ cpu NOTIFY updated)
  Q_PROPERTY(int memory READ memory NOTIFY updated)
  Q_PROPERTY(int swap READ swap NOTIFY updated)
  // Bytes.
  Q_PROPERTY(qint64 memoryUsed READ memoryUsed NOTIFY updated)
  Q_PROPERTY(qint64 memoryTotal READ memoryTotal NOTIFY updated)
  Q_PROPERTY(qint64 swapUsed READ swapUsed NOTIFY updated)
  Q_PROPERTY(qint64 swapTotal READ swapTotal NOTIFY updated)
  // Bytes a second, and in all since boot, over every interface but lo.
  Q_PROPERTY(qint64 upRate READ upRate NOTIFY updated)
  Q_PROPERTY(qint64 downRate READ downRate NOTIFY updated)
  Q_PROPERTY(qint64 upTotal READ upTotal NOTIFY updated)
  Q_PROPERTY(qint64 downTotal READ downTotal NOTIFY updated)
  // Watts the battery takes in, below 0 while it runs the machine.
  Q_PROPERTY(double batteryWatts READ batteryWatts NOTIFY updated)
  // The processor's average temperature, in degrees Celsius.
  Q_PROPERTY(double cpuTemperature READ cpuTemperature NOTIFY updated)

 public:
  explicit SystemStats(QObject* parent = nullptr);

  bool active() const { return timer_.isActive(); }
  void setActive(bool active);

  /// Reads the figures again now.
  Q_INVOKABLE void refresh() { Refresh(); }

  int cpu() const { return cpu_; }
  int memory() const { return memory_; }
  int swap() const { return swap_; }
  qint64 memoryUsed() const { return memory_used_; }
  qint64 memoryTotal() const { return memory_total_; }
  qint64 swapUsed() const { return swap_used_; }
  qint64 swapTotal() const { return swap_total_; }
  qint64 upRate() const { return up_rate_; }
  qint64 downRate() const { return down_rate_; }
  qint64 upTotal() const { return up_total_; }
  qint64 downTotal() const { return down_total_; }
  double batteryWatts() const { return battery_watts_; }
  double cpuTemperature() const { return cpu_temperature_; }

 signals:
  void activeChanged();
  void updated();

 private:
  void Refresh();
  void ReadCpu();
  void ReadMemory();
  void ReadNetwork();
  void ReadBattery();
  void ReadTemperature();

  QTimer timer_;
  // The last counts, for the differences.
  quint64 cpu_busy_ = 0;
  quint64 cpu_total_ = 0;
  bool have_network_ = false;
  QElapsedTimer network_clock_;

  int cpu_ = 0;
  int memory_ = 0;
  int swap_ = 0;
  qint64 memory_used_ = 0;
  qint64 memory_total_ = 0;
  qint64 swap_used_ = 0;
  qint64 swap_total_ = 0;
  qint64 up_rate_ = 0;
  qint64 down_rate_ = 0;
  qint64 up_total_ = 0;
  qint64 down_total_ = 0;
  double battery_watts_ = 0;
  double cpu_temperature_ = 0;
};

}  // namespace dock

#endif  // SRC_DOCK_SYSTEM_STATS_H_
