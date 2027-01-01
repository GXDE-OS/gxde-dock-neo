// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_PLUGIN_SETTINGS_H_
#define SRC_DOCK_PLUGIN_SETTINGS_H_

#include <QObject>
#include <QString>
#include <QVariant>
#include <QVariantMap>

namespace dock {

/**
 * @brief The plugin settings the original dock keeps in its daemon, such as
 *        the clock's format and the fashion tray's held items, so both docks
 *        share them, and this dock's own switches for the plugins.
 *
 * @details The settings are one JSON object of objects, one per plugin name
 *          ("datetime", "sound", ...). The daemon is
 *          @c top.gxde.daemon.dock, or @c com.deepin.dde.daemon.Dock where
 *          that is missing. Without either, changes live only for the
 *          session.
 *
 *          gxde-top-panel keeps its plugins' settings in the same object
 *          under the same names, so a plugin turned off there would go from
 *          the dock as well. The keys that turn a plugin on or off are
 *          therefore kept in this dock's settings file, taken over from the
 *          daemon once; the daemon's are neither followed nor written.
 */
class PluginSettings : public QObject {
  Q_OBJECT
  /// Plugin name → (key → value). Replaced as a whole on every change, so
  /// bindings that read it follow.
  Q_PROPERTY(QVariantMap settings READ Settings NOTIFY SettingsChanged)

 public:
  explicit PluginSettings(QObject* parent = nullptr);

  QVariantMap Settings() const { return settings_; }

  /// The value of @p key for @p plugin, or @p fallback if it is unset.
  Q_INVOKABLE QVariant value(const QString& plugin, const QString& key,
    const QVariant& fallback = QVariant()) const;
  /// Sets @p key of @p plugin, here and in the daemon, or for a switch in
  /// this dock's settings file.
  Q_INVOKABLE void setValue(const QString& plugin, const QString& key,
    const QVariant& value);

 signals:
  void SettingsChanged();

 private slots:
  void Load();

 private:
  /// Moves the switches out of @p settings, the daemon's: to this dock's own
  /// the first time, dropped later on.
  void TakeSwitches(QVariantMap* settings);
  /// Puts this dock's own switches into @p settings.
  void AddSwitches(QVariantMap* settings) const;

  QString service_;
  QString path_;
  QVariantMap settings_;
  /// This dock's own switches, shaped as settings_.
  QVariantMap switches_;
};

}  // namespace dock

#endif  // SRC_DOCK_PLUGIN_SETTINGS_H_
