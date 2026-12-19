/*
 * Copyright (C) 2025 MarcusPy827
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
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QLocale>
#include <QQuickStyle>
#include <QTranslator>

#include "absl/log/globals.h"
#include "absl/log/initialize.h"
#include "absl/log/log.h"
#include "absl/strings/str_cat.h"

#include "src/components/system_tray/system_tray_handler.h"
#include "src/components/system_tray/tray_icon_image_handler.h"
#include "src/dock/dock_actions.h"
#include "src/dock/dock_settings.h"
#include "src/dock/dock_window.h"
#include "src/dock/task_model.h"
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


void LoadWaylandIconTheme() {
  if (!QGuiApplication::platformName().contains(
      QStringLiteral("wayland"), Qt::CaseInsensitive)) {
    return;
  }

  QString icon_theme = ReadGSettingsString(
    "com.deepin.dde.appearance", "icon-theme");
  if (icon_theme.isEmpty()) {
    icon_theme = ReadGSettingsString(
      "org.gnome.desktop.interface", "icon-theme");
  }
  if (icon_theme.isEmpty()) {
    LOG(WARNING) << absl::StrCat("No Wayland icon theme found in GSettings.");
    return;
  }

  QIcon::setThemeName(icon_theme);
  LOG(INFO) << absl::StrCat("Loaded Wayland icon theme from GSettings: ",
    icon_theme.toStdString(), ".");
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

  // GXDE-Wlcom is a native Wayland compositor. Desktop-wide compatibility
  // settings may put DXcb before Wayland, so override them before QApplication
  // selects its QPA plugin.
  if (panel::backend::IsGxdeWlcom()) {
    qputenv("QT_QPA_PLATFORM", "wayland");
    LOG(INFO) << "GXDE-Wlcom detected, enforcing the Wayland QPA backend.";
  }

  // A desktop-wide platform theme must not restyle the dock; GXTK7 gives
  // the menus the GXDE look.
  qputenv("QT_QPA_PLATFORMTHEME", "");
  QQuickStyle::setStyle(QStringLiteral("Gxde"));
  panel::backend::InitSystemTrayTypes();

  QApplication app(argc, argv);
  app.setApplicationName(QStringLiteral("gxde-dock"));
  app.setQuitOnLastWindowClosed(false);
  LoadWaylandIconTheme();

  QTranslator translator;
  if (translator.load(QLocale::system(), QStringLiteral("HuskyPanel"),
      QStringLiteral("_"), QStringLiteral(":/translations/translations"))) {
    app.installTranslator(&translator);
  }

  auto* settings = new dock::DockSettings(&app);
  auto* tracker = dock::CreateWindowTracker(&app).release();
  auto* tasks = new dock::TaskModel(settings, tracker, &app);
  auto* tray = new panel::frontend::SystemTrayHandler(&app);

  QQmlApplicationEngine engine;
  engine.addImageProvider("icon", new panel::utils::XdgIconHandler());
  engine.addImageProvider("trayicon",
    new panel::frontend::TrayIconImageHandler(tray));

  QQmlContext* context = engine.rootContext();
  context->setContextProperty("DockSettings", settings);
  context->setContextProperty("TaskModel", tasks);
  context->setContextProperty("TrayHandler", tray);
  context->setContextProperty("DockActions", new dock::DockActions(&app));
  context->setContextProperty("DockWindow", new dock::DockWindow(&app));

  engine.load(QUrl(QStringLiteral("qrc:/ui/interfaces/dock/Dock.qml")));
  if (engine.rootObjects().isEmpty()) {
    LOG(ERROR) << "Failed to load the dock window.";
    return -1;
  }

  return app.exec();
}
