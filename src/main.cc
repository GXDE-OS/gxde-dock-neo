/*
 * Copyright (C) 2027 CharOfString <root@charofstring.cc>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#include <gio/gio.h>

#include <QApplication>
#include <QFont>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QtQml/qqml.h>
#include <QQmlContext>
#include <QLocale>
#include <QQuickStyle>
#include <QTemporaryDir>
#include <QTranslator>

#include "absl/log/globals.h"
#include "absl/log/initialize.h"
#include "absl/log/log.h"
#include "absl/strings/str_cat.h"

#include "src/components/battery_indicator/battery_indicator.h"
#include "src/components/bluetooth/bluetooth_handler.h"
#include "src/components/network_control/network_control_handler.h"
#include "src/components/system_tray/system_tray_handler.h"
#include "src/components/system_tray/tray_icon_image_handler.h"
#include "src/dock/plugin_paths.h"
#include "src/dock/plugin_settings.h"
#include "src/dock/smart_hide.h"
#include "src/dock/trash_info.h"
#include "src/dock/system_stats.h"
#include "src/dock/device_usage.h"
#include "src/components/volume_control/volume_control_handler.h"
#include "src/dock/dock_actions.h"
#include "src/dock/dock_settings.h"
#include "src/dock/dock_window.h"
#include "src/dock/session.h"
#include "src/dock/task_model.h"
#include "src/dock/window_thumbnail.h"
#include "src/dock/window_tracker/window_tracker.h"
#include "src/info_server/current_window/current_window_provider_factory.h"
#include "src/info_server/tray_handler/tray_def.h"
#include "src/utils/xdg_icon_handler/xdg_icon_handler.h"

QString ReadGSettingsString(const char* schema_id, const char* key) {
  GSettingsSchemaSource* source = g_settings_schema_source_get_default();
  if (source == nullptr) {
    return {};
  }

  GSettingsSchema* schema = g_settings_schema_source_lookup(
    source, schema_id, true);
  if (schema == nullptr || !g_settings_schema_has_key(schema, key)) {
    if (schema != nullptr) {
      g_settings_schema_unref(schema);
    }
    return {};
  }

  GSettings* settings = g_settings_new_full(schema, nullptr, nullptr);
  gchar* value = g_settings_get_string(settings, key);
  const QString result = QString::fromUtf8(value);
  g_free(value);
  g_object_unref(settings);
  g_settings_schema_unref(schema);
  return result;
}


void LoadIconTheme() {
  QString icon_theme = ReadGSettingsString(
    "com.deepin.dde.appearance", "icon-theme");
  if (icon_theme.isEmpty()) {
    icon_theme = ReadGSettingsString(
      "org.gnome.desktop.interface", "icon-theme");
  }
  if (icon_theme.isEmpty()) {
    LOG(WARNING) << absl::StrCat("No icon theme found in GSettings.");
    return;
  }

  QIcon::setThemeName(icon_theme);
  LOG(INFO) << absl::StrCat("Loaded icon theme from GSettings: ",
    icon_theme.toStdString(), ".");
}


/**
 * @brief Uses the GXDE interface font.
 */
void LoadDesktopFont(QApplication& app) {
  const QString family = ReadGSettingsString(
    "com.deepin.dde.appearance", "font-standard");
  if (family.isEmpty()) {
    return;
  }
  QFont font = app.font();
  font.setFamily(family);

  GSettingsSchemaSource* source = g_settings_schema_source_get_default();
  GSettingsSchema* schema = source == nullptr ? nullptr
    : g_settings_schema_source_lookup(source, "com.deepin.dde.appearance", true);
  if (schema != nullptr) {
    if (g_settings_schema_has_key(schema, "font-size")) {
      GSettings* settings = g_settings_new_full(schema, nullptr, nullptr);
      const double size = g_settings_get_double(settings, "font-size");
      if (size > 0) {
        font.setPointSizeF(size);
      }
      g_object_unref(settings);
    }
    g_settings_schema_unref(schema);
  }
  app.setFont(font);
}


/**
 * @brief Application entry point.
 *
 * @details Picks the platform, publishes the dock's backends to QML and loads
 *          the dock window, which places itself through @c DockWindow.
 */

int main(int argc, char *argv[]) {
  absl::InitializeLog();
  absl::SetMinLogLevel(absl::LogSeverityAtLeast::kInfo);

  const QString session_cookie = dock::TakeSessionCookie();

  // GXDE-Wlcom is a native Wayland compositor. Desktop-wide compatibility
  // settings may put DXcb before Wayland, so override them before QApplication
  // selects its QPA plugin.
  if (panel::backend::IsGxdeWlcom()) {
    qputenv("QT_QPA_PLATFORM", "wayland");
    LOG(INFO) << "GXDE-Wlcom detected, enforcing the Wayland QPA backend.";
  }

  // The dock draws itself. Without a theme named here Qt picks one from
  // XDG_CURRENT_DESKTOP, which on GXDE is deepin's, and that one loads DTK.
  // Apps the dock starts get the desktop's own value back below.
  const QByteArray desktop_theme = qgetenv("QT_QPA_PLATFORMTHEME");
  const bool had_desktop_theme = qEnvironmentVariableIsSet("QT_QPA_PLATFORMTHEME");
  qputenv("QT_QPA_PLATFORMTHEME", "generic");
  // Qt places Wayland toplevels at the screen's corner whatever we ask.
  // The dock knows where the compositor put it, and popups (tips, previews)
  // are positioned from that, so let it say so.
  qputenv("QT_WAYLAND_DISABLE_FIXED_POSITIONS", "1");
  QQuickStyle::setStyle(QStringLiteral("Gxde"));
  // No DTK plugin finds its way in: the dock draws everything itself.
  const std::unique_ptr<QTemporaryDir> plugins = dock::UsePluginsWithoutDtk();
  panel::backend::InitSystemTrayTypes();

  QApplication app(argc, argv);
  if (had_desktop_theme) {
    qputenv("QT_QPA_PLATFORMTHEME", desktop_theme);
  } else {
    qunsetenv("QT_QPA_PLATFORMTHEME");
  }
  app.setApplicationName(QStringLiteral("gxde-dock"));
  app.setQuitOnLastWindowClosed(false);
  LoadIconTheme();
  LoadDesktopFont(app);

  QTranslator translator;

  // Load i18n.
  QLocale locale = QLocale::system();
  const QLocale first(locale.uiLanguages().value(0));
  if (first.language() == QLocale::Chinese) {
    if (first.territory() == QLocale::Macao) {
      locale = QLocale(QStringLiteral("zh_HK"));
    } else if (first.territory() == QLocale::Singapore) {
      locale = QLocale(QStringLiteral("zh_CN"));
    }
  }
  if (translator.load(locale, QStringLiteral("HuskyPanel"),
      QStringLiteral("_"), QStringLiteral(":/translations/translations"))) {
    app.installTranslator(&translator);
  }

  auto* settings = new dock::DockSettings(&app);
  auto* tracker = dock::CreateWindowTracker(&app).release();
  auto* tasks = new dock::TaskModel(settings, tracker, &app);
  dock::WindowThumbnail::SetTracker(tracker);
  qmlRegisterType<dock::WindowThumbnail>("GxdeDock", 1, 0, "WindowThumbnail");
  dock::StartSniServer();
  auto* tray = new panel::frontend::SystemTrayHandler(&app);

  QQmlApplicationEngine engine;
  engine.addImageProvider("icon", new panel::utils::XdgIconHandler());
  engine.addImageProvider("trayicon",
    new panel::frontend::TrayIconImageHandler(tray));

  QQmlContext* context = engine.rootContext();
  context->setContextProperty("DockSettings", settings);
  context->setContextProperty("TaskModel", tasks);
  context->setContextProperty("TrayHandler", tray);
  context->setContextProperty("VolumeHandler",
    new panel::frontend::VolumeControlHandler(&app));
  context->setContextProperty("BatteryHandler",
    new panel::frontend::BatteryIndicator(&app));
  context->setContextProperty("NetworkHandler",
    new panel::frontend::NetworkControlHandler(&app));
  context->setContextProperty("BluetoothHandler",
    new panel::frontend::BluetoothHandler(&app));
  context->setContextProperty("DockActions", new dock::DockActions(&app));
  context->setContextProperty("PluginSettings",
    new dock::PluginSettings(&app));
  context->setContextProperty("TrashInfo", new dock::TrashInfo(&app));
  context->setContextProperty("SystemStats", new dock::SystemStats(&app));
  context->setContextProperty("DeviceUsage", new dock::DeviceUsage(&app));
  auto* window = new dock::DockWindow(&app);
  context->setContextProperty("DockWindow", window);
  context->setContextProperty("SmartHide", new dock::SmartHide(&app));

  engine.load(QUrl(QStringLiteral("qrc:/ui/interfaces/dock/Dock.qml")));
  if (engine.rootObjects().isEmpty()) {
    LOG(ERROR) << "Failed to load the dock window.";
    // The session starts the desktop only once the dock has reported, or
    // after a long wait with a black screen.
    dock::RegisterSession(session_cookie, true);
    return -1;
  }

  dock::DockAdaptor::Publish(window);
  dock::RegisterSession(session_cookie);

  return app.exec();
}
