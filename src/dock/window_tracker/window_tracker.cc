// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/window_tracker/window_tracker.h"

#include <QGuiApplication>
#include <QTimer>

#include "absl/log/log.h"
#include "src/dock/window_tracker/kywc_window_tracker.h"
#include "src/dock/window_tracker/wlr_window_tracker.h"
#include "src/dock/window_tracker/xcb_window_tracker.h"

namespace dock {
namespace {

/// For sessions we cannot track: the dock still shows its docked apps.
class NullWindowTracker : public WindowTracker {
 public:
  using WindowTracker::WindowTracker;

  QList<WindowInfo> Windows() const override { return {}; }
  void Activate(WindowId) override {}
  void Minimize(WindowId) override {}
  void Close(WindowId) override {}
};

}  // namespace

void WindowTracker::RequestCapture(WindowId id, const QSize&) {
  // Answered later, like a real capture, so callers need one code path.
  QTimer::singleShot(0, this, [this, id]() { emit Captured(id, {}); });
}

std::unique_ptr<WindowTracker> CreateWindowTracker(QObject* parent) {
  const QString platform = QGuiApplication::platformName();

  if (platform == QLatin1String("xcb")) {
    LOG(INFO) << "Tracking windows through EWMH.";
    return std::make_unique<XcbWindowTracker>(parent);
  }

  if (platform.startsWith(QLatin1String("wayland"))) {
    // flakewm has both; only its own protocol tells windows' workspaces.
    auto kywc = std::make_unique<KywcWindowTracker>(parent);
    if (kywc->Available()) {
      LOG(INFO) << "Tracking windows through kywc-toplevel.";
      return kywc;
    }
    // KWin does not offer wlr-foreign-toplevel-management; the tracker then
    // stays empty, which is the same as the null tracker.
    LOG(INFO) << "Tracking windows through wlr-foreign-toplevel-management.";
    return std::make_unique<WlrWindowTracker>(parent);
  }

  LOG(WARNING) << "No window tracking for the platform "
               << platform.toStdString() << ".";
  return std::make_unique<NullWindowTracker>(parent);
}

}  // namespace dock
