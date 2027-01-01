// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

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
 * @details @c com.deepin.dde.dock holds the display mode, icon size, the
 *          docked apps, the position, the hide mode and window splitting; @c com.deepin.dde.appearance holds the panel opacity.
 *          Whether the dock wears its modern look, whether its apps are
 *          centred, and whether each workspace has its own windows in the
 *          dock, are this dock's own, kept in its settings file:
 *          the original knows none of them.
 *          A missing schema is not an error: the defaults below apply and
 *          changes live only for the session.
 */
class DockSettings : public QObject {
  Q_OBJECT
  Q_PROPERTY(bool fashionMode READ FashionMode WRITE SetFashionMode
    NOTIFY DisplayModeChanged)
  /// The modern look of either mode.
  Q_PROPERTY(bool modern READ Modern WRITE SetModern NOTIFY ModernChanged)
  /// Whether efficient mode's modern look has the apps in the middle of the
  /// room between the launcher and the tray, rather than by the launcher.
  Q_PROPERTY(bool centered READ Centered WRITE SetCentered
    NOTIFY CenteredChanged)
  Q_PROPERTY(int iconSize READ IconSize WRITE SetIconSize
    NOTIFY IconSizeChanged)
  Q_PROPERTY(qreal opacity READ Opacity NOTIFY OpacityChanged)
  Q_PROPERTY(QStringList dockedApps READ DockedApps NOTIFY DockedAppsChanged)
  /// "top", "right", "bottom" or "left".
  Q_PROPERTY(QString position READ Position WRITE SetPosition
    NOTIFY PositionChanged)
  /// "keep-showing", "keep-hidden" or "smart-hide".
  Q_PROPERTY(QString hideMode READ HideMode WRITE SetHideMode
    NOTIFY HideModeChanged)
  /// Whether each window has an item of its own.
  Q_PROPERTY(bool windowSplit READ WindowSplit WRITE SetWindowSplit
    NOTIFY WindowSplitChanged)
  /// Whether the dock shows only the windows of the current workspace.
  Q_PROPERTY(bool currentWorkspaceOnly READ CurrentWorkspaceOnly
    WRITE SetCurrentWorkspaceOnly NOTIFY CurrentWorkspaceOnlyChanged)

 public:
  static constexpr int kIconSizeSmall = 30;
  static constexpr int kIconSizeMedium = 36;
  static constexpr int kIconSizeLarge = 48;

  explicit DockSettings(QObject* parent = nullptr);
  ~DockSettings() override;

  bool FashionMode() const { return fashion_mode_; }
  void SetFashionMode(bool fashion);

  bool Modern() const { return modern_; }
  void SetModern(bool modern);

  bool Centered() const { return centered_; }
  void SetCentered(bool centered);

  int IconSize() const { return icon_size_; }
  void SetIconSize(int size);

  qreal Opacity() const { return opacity_; }

  QString Position() const { return position_; }
  void SetPosition(const QString& position);

  QString HideMode() const { return hide_mode_; }
  void SetHideMode(const QString& mode);

  bool WindowSplit() const { return window_split_; }
  void SetWindowSplit(bool split);

  bool CurrentWorkspaceOnly() const { return current_workspace_only_; }
  void SetCurrentWorkspaceOnly(bool only);

  /// Desktop ids (with the ".desktop" suffix) in dock order.
  QStringList DockedApps() const { return docked_apps_; }
  void SetDockedApps(const QStringList& desktop_ids);

 signals:
  void DisplayModeChanged();
  void ModernChanged();
  void CenteredChanged();
  void IconSizeChanged();
  void OpacityChanged();
  void DockedAppsChanged();
  void PositionChanged();
  void HideModeChanged();
  void WindowSplitChanged();
  void CurrentWorkspaceOnlyChanged();

 private:
  static void OnDockKeyChanged(GSettings* settings, const char* key,
    void* self);
  static void OnAppearanceKeyChanged(GSettings* settings, const char* key,
    void* self);

  /// On the first start only: carries over the original dock's Deepin V20
  /// and V23 modes, which this dock does not have, to its GXDE looks.
  void AdoptOriginalMode();
  void ReadDisplayMode();
  void ReadIconSize();
  void ReadOpacity();
  void ReadDockedApps();
  void ReadPosition();
  void ReadHideMode();
  void ReadWindowSplit();
  /// Writes a string key, or keeps the value for the session without one.
  bool WriteString(const char* key, const QString& value);

  GSettings* dock_gsettings_ = nullptr;
  GSettings* appearance_gsettings_ = nullptr;

  bool fashion_mode_ = false;
  bool modern_ = true;
  bool centered_ = false;
  int icon_size_ = kIconSizeMedium;
  qreal opacity_ = 0.4;
  QStringList docked_apps_;
  QString position_ = QStringLiteral("bottom");
  QString hide_mode_ = QStringLiteral("keep-showing");
  bool window_split_ = false;
  bool current_workspace_only_ = true;
};

}  // namespace dock

#endif  // SRC_DOCK_DOCK_SETTINGS_H_
