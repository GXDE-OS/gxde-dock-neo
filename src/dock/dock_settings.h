// SPDX-License-Identifier: GPL-3.0-or-later

#ifndef SRC_DOCK_DOCK_SETTINGS_H_
#define SRC_DOCK_DOCK_SETTINGS_H_

#include <QObject>
#include <QString>
#include <QStringList>

typedef struct _GSettings GSettings;

namespace dock {

/**
 * @brief Dock preferences, backed by the GSettings schemas the original
 *        gxde-dock already uses, so both docks share one configuration.
 *
 * @details @c com.deepin.dde.dock holds the display mode, icon size and the
 *          docked apps; @c com.deepin.dde.appearance holds the panel opacity.
 *          A missing schema is not an error: the defaults below apply and
 *          changes live only for the session.
 */
class DockSettings : public QObject {
  Q_OBJECT
  Q_PROPERTY(bool fashionMode READ FashionMode WRITE SetFashionMode
    NOTIFY DisplayModeChanged)
  Q_PROPERTY(int iconSize READ IconSize WRITE SetIconSize
    NOTIFY IconSizeChanged)
  Q_PROPERTY(qreal opacity READ Opacity NOTIFY OpacityChanged)
  Q_PROPERTY(QStringList dockedApps READ DockedApps NOTIFY DockedAppsChanged)

 public:
  static constexpr int kIconSizeSmall = 30;
  static constexpr int kIconSizeMedium = 36;
  static constexpr int kIconSizeLarge = 48;

  explicit DockSettings(QObject* parent = nullptr);
  ~DockSettings() override;

  bool FashionMode() const { return fashion_mode_; }
  void SetFashionMode(bool fashion);

  int IconSize() const { return icon_size_; }
  void SetIconSize(int size);

  qreal Opacity() const { return opacity_; }

  /// Desktop ids (with the ".desktop" suffix) in dock order.
  QStringList DockedApps() const { return docked_apps_; }
  void SetDockedApps(const QStringList& desktop_ids);

 signals:
  void DisplayModeChanged();
  void IconSizeChanged();
  void OpacityChanged();
  void DockedAppsChanged();

 private:
  static void OnDockKeyChanged(GSettings* settings, const char* key,
    void* self);
  static void OnAppearanceKeyChanged(GSettings* settings, const char* key,
    void* self);

  void ReadDisplayMode();
  void ReadIconSize();
  void ReadOpacity();
  void ReadDockedApps();

  GSettings* dock_gsettings_ = nullptr;
  GSettings* appearance_gsettings_ = nullptr;

  bool fashion_mode_ = false;
  int icon_size_ = kIconSizeMedium;
  qreal opacity_ = 0.4;
  QStringList docked_apps_;
};

}  // namespace dock

#endif  // SRC_DOCK_DOCK_SETTINGS_H_
