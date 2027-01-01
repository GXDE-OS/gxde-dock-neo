// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/system_stats.h"

#include <QDir>
#include <QFile>
#include <QTextStream>

#include <cmath>

namespace dock {
namespace {

QByteArray ReadAll(const QString& path) {
  QFile file(path);
  if (!file.open(QIODevice::ReadOnly)) return {};
  return file.readAll();
}

int Percent(qint64 part, qint64 whole) {
  return whole > 0 ? qBound(0, int(std::lround(part * 100.0 / whole)), 100) : 0;
}

}  // namespace

SystemStats::SystemStats(QObject* parent) : QObject(parent) {
  timer_.setInterval(1000);
  connect(&timer_, &QTimer::timeout, this, &SystemStats::Refresh);
}

void SystemStats::setActive(bool active) {
  if (active == timer_.isActive()) return;
  if (active) {
    // The rates start from this first reading.
    have_network_ = false;
    Refresh();
    timer_.start();
  } else {
    timer_.stop();
  }
  emit activeChanged();
}

void SystemStats::Refresh() {
  ReadCpu();
  ReadMemory();
  ReadNetwork();
  ReadBattery();
  ReadTemperature();
  emit updated();
}

void SystemStats::ReadCpu() {
  // "cpu  user nice system idle iowait irq softirq steal ...", in ticks.
  const QList<QByteArray> fields =
    ReadAll(QStringLiteral("/proc/stat")).split('\n').value(0).simplified().split(' ');
  if (fields.size() < 9 || fields[0] != "cpu") return;
  quint64 values[8];
  for (int i = 0; i < 8; ++i) values[i] = fields[i + 1].toULongLong();
  const quint64 busy = values[0] + values[1] + values[2];
  quint64 total = 0;
  for (quint64 value : values) total += value;
  if (total > cpu_total_ && busy >= cpu_busy_ && cpu_total_ > 0) {
    cpu_ = Percent(qint64(busy - cpu_busy_), qint64(total - cpu_total_));
  }
  cpu_busy_ = busy;
  cpu_total_ = total;
}

void SystemStats::ReadMemory() {
  qint64 total = 0, available = 0, swap_total = 0, swap_free = 0;
  for (const QByteArray& line : ReadAll(QStringLiteral("/proc/meminfo")).split('\n')) {
    const QList<QByteArray> parts = line.simplified().split(' ');
    if (parts.size() < 2) continue;
    const qint64 bytes = parts[1].toLongLong() * 1024;
    if (parts[0] == "MemTotal:") total = bytes;
    else if (parts[0] == "MemAvailable:") available = bytes;
    else if (parts[0] == "SwapTotal:") swap_total = bytes;
    else if (parts[0] == "SwapFree:") swap_free = bytes;
  }
  memory_total_ = total;
  memory_used_ = total - available;
  memory_ = Percent(memory_used_, total);
  swap_total_ = swap_total;
  swap_used_ = swap_total - swap_free;
  swap_ = Percent(swap_used_, swap_total);
}

void SystemStats::ReadNetwork() {
  // Two header lines, then "name: rx_bytes ... (8 fields) tx_bytes ...".
  qint64 down = 0, up = 0;
  const QList<QByteArray> lines = ReadAll(QStringLiteral("/proc/net/dev")).split('\n');
  for (int i = 2; i < lines.size(); ++i) {
    const int colon = lines[i].indexOf(':');
    if (colon < 0) continue;
    if (lines[i].left(colon).trimmed() == "lo") continue;
    const QList<QByteArray> fields = lines[i].mid(colon + 1).simplified().split(' ');
    if (fields.size() < 9) continue;
    down += fields[0].toLongLong();
    up += fields[8].toLongLong();
  }
  const qint64 elapsed = network_clock_.restart();
  if (have_network_ && elapsed > 0) {
    down_rate_ = qMax<qint64>(0, down - down_total_) * 1000 / elapsed;
    up_rate_ = qMax<qint64>(0, up - up_total_) * 1000 / elapsed;
  } else {
    down_rate_ = up_rate_ = 0;
  }
  down_total_ = down;
  up_total_ = up;
  have_network_ = true;
}

void SystemStats::ReadBattery() {
  double watts = 0;
  const QDir supplies(QStringLiteral("/sys/class/power_supply"));
  for (const QString& name : supplies.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
    const QString base = supplies.filePath(name) + QLatin1Char('/');
    if (ReadAll(base + QStringLiteral("type")).trimmed() != "Battery") continue;
    // Microwatts, or microamps times microvolts.
    double power = ReadAll(base + QStringLiteral("power_now")).trimmed().toDouble() / 1e6;
    if (power == 0) {
      power = ReadAll(base + QStringLiteral("current_now")).trimmed().toDouble() / 1e6
            * ReadAll(base + QStringLiteral("voltage_now")).trimmed().toDouble() / 1e6;
    }
    const bool discharging =
      ReadAll(base + QStringLiteral("status")).trimmed() == "Discharging";
    watts += discharging ? -std::abs(power) : std::abs(power);
  }
  battery_watts_ = watts;
}

void SystemStats::ReadTemperature() {
  // The processor's sensors, as the kernel's drivers for it name them.
  static const QList<QByteArray> kCpuSensors = {"coretemp", "k10temp", "k8temp",
                                                "cpu_hwmon", "zenpower"};
  qint64 sum = 0;
  int count = 0;
  const QDir monitors(QStringLiteral("/sys/class/hwmon"));
  for (const QString& name : monitors.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
    const QDir monitor(monitors.filePath(name));
    const QByteArray driver = ReadAll(monitor.filePath(QStringLiteral("name")))
                                .trimmed().replace('-', '_');
    if (!kCpuSensors.contains(driver)) continue;
    for (const QString& file :
         monitor.entryList({QStringLiteral("temp*_input")}, QDir::Files)) {
      sum += ReadAll(monitor.filePath(file)).trimmed().toLongLong();
      ++count;
    }
  }
  if (count > 0) cpu_temperature_ = sum / count / 1000.0;
}

}  // namespace dock
