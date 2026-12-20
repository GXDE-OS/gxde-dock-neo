// SPDX-License-Identifier: GPL-3.0-or-later

#include "src/dock/plugin_settings.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QJsonDocument>
#include <QJsonObject>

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

}  // namespace

PluginSettings::PluginSettings(QObject* parent) : QObject(parent) {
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
      const QVariantMap settings =
        QJsonDocument::fromJson(reply.value().toUtf8()).object().toVariantMap();
      if (settings == settings_) return;
      settings_ = settings;
      emit SettingsChanged();
    });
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
