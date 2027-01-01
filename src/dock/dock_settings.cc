// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

// GLib headers use "signals" as an identifier: include them before Qt's.
#include <gio/gio.h>

#include "src/dock/dock_settings.h"

#include <cstring>

#include <QDir>
#include <QFile>
#include <QSettings>

#include "absl/log/log.h"

namespace dock {
namespace {

constexpr char kDockSchema[] = "com.deepin.dde.dock";
constexpr char kAppearanceSchema[] = "com.deepin.dde.appearance";

constexpr char kKeyDisplayMode[] = "display-mode";
constexpr char kKeyIconSize[] = "icon-size";
constexpr char kKeyDockedApps[] = "docked-apps";
constexpr char kKeyOpacity[] = "opacity";
constexpr char kKeyPosition[] = "position";
constexpr char kKeyHideMode[] = "hide-mode";
constexpr char kKeyWindowSplit[] = "window-split";

// This dock's own settings: $XDG_CONFIG_HOME/GXDE/gxde-dock-neo.conf.
constexpr char kOwnOrganization[] = "GXDE";
constexpr char kOwnApplication[] = "gxde-dock-neo";
constexpr char kKeyModern[] = "Appearance/Modern";
constexpr char kKeyCentered[] = "Appearance/Centered";
constexpr char kKeyCurrentWorkspaceOnly[] = "Behavior/CurrentWorkspaceOnly";
constexpr char kKeyOriginalAdopted[] = "Migration/OriginalModeAdopted";

// The original keeps its Deepin modes out of GSettings, as files that are
// there or not, in ~/.config whatever XDG_CONFIG_HOME says. Its V20 mode is
// its V23 mode with one file more; that file alone means nothing.
constexpr char kOriginalConfig[] = "/.config/GXDE/gxde-dock/";
constexpr char kOriginalV23[] = "v23-mode";
constexpr char kOriginalV20[] = "v20-mode";
constexpr char kOriginalV23Centered[] = "v23-centered";

// The daemon stores docked apps as "/S@<desktop id without .desktop>".
constexpr char kDockedAppPrefix[] = "/S@";
constexpr char kDesktopSuffix[] = ".desktop";

GSettings* OpenSettings(const char* schema_id, const char* required_key) {
  GSettingsSchemaSource* source = g_settings_schema_source_get_default();
  if (source == nullptr) {
    return nullptr;
  }

  GSettingsSchema* schema =
    g_settings_schema_source_lookup(source, schema_id, TRUE);
  if (schema == nullptr) {
    LOG(WARNING) << "GSettings schema " << schema_id
                 << " is not installed, using built-in defaults.";
    return nullptr;
  }

  const bool usable = g_settings_schema_has_key(schema, required_key);
  g_settings_schema_unref(schema);
  if (!usable) {
    return nullptr;
  }
  return g_settings_new(schema_id);
}

QString DesktopIdFromEntry(const QString& entry) {
  QString id = entry;
  if (id.startsWith(QLatin1String(kDockedAppPrefix))) {
    id.remove(0, std::strlen(kDockedAppPrefix));
  }
  if (!id.endsWith(QLatin1String(kDesktopSuffix))) {
    id.append(QLatin1String(kDesktopSuffix));
  }
  return id;
}

QString EntryFromDesktopId(const QString& desktop_id) {
  QString name = desktop_id;
  if (name.endsWith(QLatin1String(kDesktopSuffix))) {
    name.chop(std::strlen(kDesktopSuffix));
  }
  return QLatin1String(kDockedAppPrefix) + name;
}

}  // namespace

DockSettings::DockSettings(QObject* parent) : QObject(parent) {
  dock_gsettings_ = OpenSettings(kDockSchema, kKeyDockedApps);
  appearance_gsettings_ = OpenSettings(kAppearanceSchema, kKeyOpacity);

  ReadDisplayMode();
  AdoptOriginalMode();
  // Nothing watches the settings yet for what that may have written.
  ReadDisplayMode();
  const QSettings own{QLatin1String(kOwnOrganization),
    QLatin1String(kOwnApplication)};
  modern_ = own.value(QLatin1String(kKeyModern), modern_).toBool();
  centered_ = own.value(QLatin1String(kKeyCentered), centered_).toBool();
  current_workspace_only_ = own.value(
    QLatin1String(kKeyCurrentWorkspaceOnly), current_workspace_only_).toBool();
  ReadIconSize();
  ReadOpacity();
  ReadDockedApps();
  ReadPosition();
  ReadHideMode();
  ReadWindowSplit();

  // Qt runs on the GLib main loop on Linux, so these fire without extra work.
  if (dock_gsettings_ != nullptr) {
    g_signal_connect(dock_gsettings_, "changed",
      G_CALLBACK(&DockSettings::OnDockKeyChanged), this);
  }
  if (appearance_gsettings_ != nullptr) {
    g_signal_connect(appearance_gsettings_, "changed",
      G_CALLBACK(&DockSettings::OnAppearanceKeyChanged), this);
  }
}

DockSettings::~DockSettings() {
  for (GSettings* settings : {dock_gsettings_, appearance_gsettings_}) {
    if (settings != nullptr) {
      g_signal_handlers_disconnect_by_data(settings, this);
      g_object_unref(settings);
    }
  }
}

void DockSettings::OnDockKeyChanged(GSettings*, const char* key, void* self) {
  auto* that = static_cast<DockSettings*>(self);
  if (std::strcmp(key, kKeyDisplayMode) == 0) {
    that->ReadDisplayMode();
  } else if (std::strcmp(key, kKeyIconSize) == 0) {
    that->ReadIconSize();
  } else if (std::strcmp(key, kKeyDockedApps) == 0) {
    that->ReadDockedApps();
  } else if (std::strcmp(key, kKeyPosition) == 0) {
    that->ReadPosition();
  } else if (std::strcmp(key, kKeyHideMode) == 0) {
    that->ReadHideMode();
  } else if (std::strcmp(key, kKeyWindowSplit) == 0) {
    that->ReadWindowSplit();
  }
}

void DockSettings::OnAppearanceKeyChanged(GSettings*, const char* key,
    void* self) {
  if (std::strcmp(key, kKeyOpacity) == 0) {
    static_cast<DockSettings*>(self)->ReadOpacity();
  }
}

void DockSettings::AdoptOriginalMode() {
  QSettings own{QLatin1String(kOwnOrganization),
    QLatin1String(kOwnApplication)};
  if (own.value(QLatin1String(kKeyOriginalAdopted), false).toBool()) {
    return;
  }
  own.setValue(QLatin1String(kKeyOriginalAdopted), true);
  // Whoever has chosen a look in this dock keeps it.
  if (own.contains(QLatin1String(kKeyModern))) {
    return;
  }

  const auto has = [](const char* flag) {
    return QFile::exists(QDir::homePath() + QLatin1String(kOriginalConfig)
                         + QLatin1String(flag));
  };
  if (!has(kOriginalV23)) {
    return;
  }
  // V20's floating capsules are closest to the fashion mode, V23's bar to
  // the efficient one.
  const bool fashion = has(kOriginalV20);
  LOG(INFO) << "Taking over the original dock's Deepin "
            << (fashion ? "V20" : "V23") << " mode as the "
            << (fashion ? "fashion" : "efficient") << " mode.";
  own.setValue(QLatin1String(kKeyModern), true);
  if (!fashion && !own.contains(QLatin1String(kKeyCentered))) {
    own.setValue(QLatin1String(kKeyCentered), has(kOriginalV23Centered));
  }
  SetFashionMode(fashion);
}

void DockSettings::ReadDisplayMode() {
  if (dock_gsettings_ == nullptr) {
    return;
  }
  gchar* mode = g_settings_get_string(dock_gsettings_, kKeyDisplayMode);
  const bool fashion = std::strcmp(mode, "fashion") == 0;
  g_free(mode);

  if (fashion != fashion_mode_) {
    fashion_mode_ = fashion;
    emit DisplayModeChanged();
  }
}

void DockSettings::ReadIconSize() {
  if (dock_gsettings_ == nullptr) {
    return;
  }
  const int size = static_cast<int>(
    g_settings_get_uint(dock_gsettings_, kKeyIconSize));
  if (size > 0 && size != icon_size_) {
    icon_size_ = size;
    emit IconSizeChanged();
  }
}

void DockSettings::ReadOpacity() {
  if (appearance_gsettings_ == nullptr) {
    return;
  }
  const qreal opacity = qBound(0.0,
    g_settings_get_double(appearance_gsettings_, kKeyOpacity), 1.0);
  if (!qFuzzyCompare(opacity, opacity_)) {
    opacity_ = opacity;
    emit OpacityChanged();
  }
}

void DockSettings::ReadDockedApps() {
  if (dock_gsettings_ == nullptr) {
    return;
  }
  gchar** entries = g_settings_get_strv(dock_gsettings_, kKeyDockedApps);
  QStringList apps;
  for (gchar** it = entries; it != nullptr && *it != nullptr; ++it) {
    const QString id = DesktopIdFromEntry(QString::fromUtf8(*it));
    if (!apps.contains(id)) {
      apps.append(id);
    }
  }
  g_strfreev(entries);

  if (apps != docked_apps_) {
    docked_apps_ = apps;
    emit DockedAppsChanged();
  }
}

void DockSettings::SetModern(bool modern) {
  if (modern == modern_) {
    return;
  }
  QSettings(QLatin1String(kOwnOrganization), QLatin1String(kOwnApplication))
    .setValue(QLatin1String(kKeyModern), modern);
  modern_ = modern;
  emit ModernChanged();
}

void DockSettings::SetCentered(bool centered) {
  if (centered == centered_) {
    return;
  }
  QSettings(QLatin1String(kOwnOrganization), QLatin1String(kOwnApplication))
    .setValue(QLatin1String(kKeyCentered), centered);
  centered_ = centered;
  emit CenteredChanged();
}

void DockSettings::SetCurrentWorkspaceOnly(bool only) {
  if (only == current_workspace_only_) {
    return;
  }

  QSettings(QLatin1String(kOwnOrganization), QLatin1String(kOwnApplication))
    .setValue(QLatin1String(kKeyCurrentWorkspaceOnly), only);
  current_workspace_only_ = only;
  emit CurrentWorkspaceOnlyChanged();
}

void DockSettings::SetFashionMode(bool fashion) {
  if (fashion == fashion_mode_) {
    return;
  }
  if (dock_gsettings_ != nullptr) {
    // The "changed" handler updates the property.
    g_settings_set_string(dock_gsettings_, kKeyDisplayMode,
      fashion ? "fashion" : "efficient");
    return;
  }
  fashion_mode_ = fashion;
  emit DisplayModeChanged();
}

bool DockSettings::WriteString(const char* key, const QString& value) {
  if (dock_gsettings_ == nullptr) {
    return false;
  }
  // The "changed" handler updates the property.
  g_settings_set_string(dock_gsettings_, key, value.toUtf8().constData());
  return true;
}

void DockSettings::ReadPosition() {
  if (dock_gsettings_ == nullptr) {
    return;
  }
  gchar* value = g_settings_get_string(dock_gsettings_, kKeyPosition);
  const QString position = QString::fromUtf8(value);
  g_free(value);
  if (position != position_) {
    position_ = position;
    emit PositionChanged();
  }
}

void DockSettings::SetPosition(const QString& position) {
  static const QStringList kPositions = {QStringLiteral("top"),
    QStringLiteral("right"), QStringLiteral("bottom"), QStringLiteral("left")};
  if (position == position_ || !kPositions.contains(position)) {
    return;
  }
  if (!WriteString(kKeyPosition, position)) {
    position_ = position;
    emit PositionChanged();
  }
}

void DockSettings::ReadHideMode() {
  if (dock_gsettings_ == nullptr) {
    return;
  }
  gchar* value = g_settings_get_string(dock_gsettings_, kKeyHideMode);
  const QString mode = QString::fromUtf8(value);
  g_free(value);
  if (mode != hide_mode_) {
    hide_mode_ = mode;
    emit HideModeChanged();
  }
}

void DockSettings::SetHideMode(const QString& mode) {
  static const QStringList kModes = {QStringLiteral("keep-showing"),
    QStringLiteral("keep-hidden"), QStringLiteral("smart-hide")};
  if (mode == hide_mode_ || !kModes.contains(mode)) {
    return;
  }
  if (!WriteString(kKeyHideMode, mode)) {
    hide_mode_ = mode;
    emit HideModeChanged();
  }
}

void DockSettings::ReadWindowSplit() {
  if (dock_gsettings_ == nullptr) {
    return;
  }
  const bool split = g_settings_get_boolean(dock_gsettings_, kKeyWindowSplit);
  if (split != window_split_) {
    window_split_ = split;
    emit WindowSplitChanged();
  }
}

void DockSettings::SetWindowSplit(bool split) {
  if (split == window_split_) {
    return;
  }
  if (dock_gsettings_ != nullptr) {
    g_settings_set_boolean(dock_gsettings_, kKeyWindowSplit, split);
    return;
  }
  window_split_ = split;
  emit WindowSplitChanged();
}

void DockSettings::SetIconSize(int size) {
  if (size <= 0 || size == icon_size_) {
    return;
  }
  if (dock_gsettings_ != nullptr) {
    g_settings_set_uint(dock_gsettings_, kKeyIconSize,
      static_cast<guint>(size));
    return;
  }
  icon_size_ = size;
  emit IconSizeChanged();
}

void DockSettings::SetDockedApps(const QStringList& desktop_ids) {
  if (desktop_ids == docked_apps_) {
    return;
  }
  if (dock_gsettings_ != nullptr) {
    QList<QByteArray> storage;
    storage.reserve(desktop_ids.size());
    for (const QString& id : desktop_ids) {
      storage.append(EntryFromDesktopId(id).toUtf8());
    }
    QList<const gchar*> strv;
    strv.reserve(storage.size() + 1);
    for (const QByteArray& entry : storage) {
      strv.append(entry.constData());
    }
    strv.append(nullptr);
    g_settings_set_strv(dock_gsettings_, kKeyDockedApps, strv.constData());
    return;
  }
  docked_apps_ = desktop_ids;
  emit DockedAppsChanged();
}

}  // namespace dock
