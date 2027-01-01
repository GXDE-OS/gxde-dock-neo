// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/plugin_settings.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>

#include "absl/log/log.h"

namespace dock {
namespace {

struct Daemon {
  const char* service;
  const char* path;
};

constexpr Daemon kDaemons[] = {
  {"top.gxde.daemon.dock", "/top/gxde/daemon/dock"},
  {"com.deepin.dde.daemon.Dock", "/com/deepin/dde/daemon/Dock"},
};

// This dock's own settings: $XDG_CONFIG_HOME/GXDE/gxde-dock-neo.conf.
constexpr char kOwnOrganization[] = "GXDE";
constexpr char kOwnApplication[] = "gxde-dock-neo";
constexpr char kGroupPlugins[] = "Plugins";
constexpr char kKeySwitchesAdopted[] = "Migration/PluginSwitchesAdopted";

/// The keys the plugins keep their switch in.
bool IsSwitch(const QString& key) {
  return key == QLatin1String("enable") || key == QLatin1String("disabled");
}

void SaveSwitch(QSettings* own, const QString& plugin, const QString& key,
    const QVariant& value) {
  own->setValue(QLatin1String(kGroupPlugins) + QLatin1Char('/') + plugin
                + QLatin1Char('/') + key, value.toBool());
}

}  // namespace

PluginSettings::PluginSettings(QObject* parent) : QObject(parent) {
  QSettings own{QLatin1String(kOwnOrganization),
    QLatin1String(kOwnApplication)};
  own.beginGroup(QLatin1String(kGroupPlugins));

  for (const QString& plugin : own.childGroups()) {
    own.beginGroup(plugin);
    QVariantMap group;
    for (const QString& key : own.childKeys()) {
      if (IsSwitch(key)) group.insert(key, own.value(key).toBool());
    }
  
    own.endGroup();
    switches_.insert(plugin, group);
  }
  AddSwitches(&settings_);

  QDBusConnection bus = QDBusConnection::sessionBus();
  QDBusConnectionInterface* bus_interface = bus.interface();
  if (bus_interface == nullptr) return;
  const QStringList activatable =
    bus_interface->activatableServiceNames().value();
  for (const Daemon& daemon : kDaemons) {
    const QString service = QLatin1String(daemon.service);
    if (bus_interface->isServiceRegistered(service).value()
        || activatable.contains(service)) {
      service_ = service;
      path_ = QLatin1String(daemon.path);
      break;
    }
  }
  if (service_.isEmpty()) {
    LOG(WARNING) << "No dock daemon: plugin settings are not kept.";
    return;
  }
  // Another dock changed them.
  bus.connect(service_, path_, service_,
    QStringLiteral("PluginSettingsSynced"), this, SLOT(Load()));
  Load();
}

void PluginSettings::Load() {
  QDBusMessage message = QDBusMessage::createMethodCall(service_, path_,
    service_, QStringLiteral("GetPluginSettings"));
  auto* watcher = new QDBusPendingCallWatcher(
    QDBusConnection::sessionBus().asyncCall(message), this);
  connect(watcher, &QDBusPendingCallWatcher::finished, this,
    [this](QDBusPendingCallWatcher* call) {
      call->deleteLater();
      QDBusPendingReply<QString> reply = *call;
      if (reply.isError()) {
        LOG(WARNING) << "Cannot read the plugin settings: "
                     << reply.error().message().toStdString();
        return;
      }
      QVariantMap settings =
        QJsonDocument::fromJson(reply.value().toUtf8()).object().toVariantMap();
      TakeSwitches(&settings);
      AddSwitches(&settings);
      if (settings == settings_) return;
      settings_ = settings;
      emit SettingsChanged();
    });
}

void PluginSettings::TakeSwitches(QVariantMap* settings) {
  QSettings own{QLatin1String(kOwnOrganization),
    QLatin1String(kOwnApplication)};
  const bool adopt =
    !own.value(QLatin1String(kKeySwitchesAdopted), false).toBool();

  for (auto plugin = settings->begin(); plugin != settings->end(); ++plugin) {
    QVariantMap group = plugin->toMap();
    QVariantMap switches = switches_.value(plugin.key()).toMap();
    for (const QString& key : group.keys()) {
      if (!IsSwitch(key)) continue;
      const QVariant value = group.take(key);
      if (!adopt || switches.contains(key)) continue;
      switches.insert(key, value.toBool());
      SaveSwitch(&own, plugin.key(), key, value);
    }

    if (!switches.isEmpty()) switches_.insert(plugin.key(), switches);
    *plugin = group;
  }
  if (adopt) own.setValue(QLatin1String(kKeySwitchesAdopted), true);
}

void PluginSettings::AddSwitches(QVariantMap* settings) const {
  for (auto it = switches_.constBegin(); it != switches_.constEnd(); ++it) {
    QVariantMap group = settings->value(it.key()).toMap();
    group.insert(it->toMap());
    settings->insert(it.key(), group);
  }
}

QVariant PluginSettings::value(const QString& plugin, const QString& key,
    const QVariant& fallback) const {
  const QVariantMap group = settings_.value(plugin).toMap();
  const auto it = group.constFind(key);
  return it == group.constEnd() || !it->isValid() ? fallback : *it;
}

void PluginSettings::setValue(const QString& plugin, const QString& key,
    const QVariant& value) {
  QVariantMap group = settings_.value(plugin).toMap();
  if (group.value(key) == value) return;
  group.insert(key, value);
  settings_.insert(plugin, group);

  if (IsSwitch(key)) {
    QVariantMap switches = switches_.value(plugin).toMap();
    switches.insert(key, value);
    switches_.insert(plugin, switches);
    QSettings own{QLatin1String(kOwnOrganization),
      QLatin1String(kOwnApplication)};
    SaveSwitch(&own, plugin, key, value);
    emit SettingsChanged();
    return;
  }

  emit SettingsChanged();

  if (service_.isEmpty()) return;
  // The daemon merges this into what it keeps, and tells every dock.
  const QJsonObject change{{plugin, QJsonObject{
    {key, QJsonValue::fromVariant(value)}}}};
  QDBusMessage message = QDBusMessage::createMethodCall(service_, path_,
    service_, QStringLiteral("MergePluginSettings"));
  message.setArguments({QString::fromUtf8(
    QJsonDocument(change).toJson(QJsonDocument::Compact))});
  QDBusConnection::sessionBus().asyncCall(message);
}

}  // namespace dock
