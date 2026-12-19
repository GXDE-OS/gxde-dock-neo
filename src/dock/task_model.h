// SPDX-License-Identifier: GPL-3.0-or-later

#ifndef SRC_DOCK_TASK_MODEL_H_
#define SRC_DOCK_TASK_MODEL_H_

#include <QAbstractListModel>
#include <QHash>
#include <QList>
#include <QString>

#include "src/dock/window_tracker/window_tracker.h"

typedef struct _GAppInfoMonitor GAppInfoMonitor;

namespace dock {

class DockSettings;

/**
 * @brief The app entries of the dock: docked apps first, in their saved
 *        order, then the running apps that are not docked.
 *
 * @details Windows are grouped into entries by desktop file. A window whose
 *          desktop file cannot be found gets an entry of its own, keyed by
 *          its app id.
 */
class TaskModel : public QAbstractListModel {
  Q_OBJECT
  Q_PROPERTY(int count READ Count NOTIFY CountChanged)

 public:
  enum Role {
    KeyRole = Qt::UserRole + 1,
    NameRole,
    IconNameRole,
    TitleRole,
    DockedRole,
    WindowCountRole,
    ActiveRole,
    AttentionRole,
    LaunchingRole,
  };
  Q_ENUM(Role)

  TaskModel(DockSettings* settings, WindowTracker* tracker,
    QObject* parent = nullptr);
  ~TaskModel() override;

  int rowCount(const QModelIndex& parent = {}) const override;
  QVariant data(const QModelIndex& index, int role) const override;
  QHash<int, QByteArray> roleNames() const override;

  int Count() const { return static_cast<int>(entries_.size()); }

  /// Left click: start the app, raise it, or minimize it when it is active.
  Q_INVOKABLE void activate(int row);
  /// Starts another instance, whatever is running.
  Q_INVOKABLE void launch(int row);
  Q_INVOKABLE void closeAll(int row);
  Q_INVOKABLE void setDocked(int row, bool docked);

 signals:
  void CountChanged();

 private:
  struct Entry {
    QString key;           // Desktop id, or "window:<app id>".
    QString desktop_id;    // Empty when no desktop file matched.
    QString name;
    QString icon_name;
    bool docked = false;
    bool launching = false;
    QList<WindowId> windows;   // In order of appearance.
    WindowId last_active = 0;
  };

  static void OnAppsChanged(GAppInfoMonitor* monitor, void* self);

  void RebuildAppIndex();
  void ResetEntries();
  void SyncDocked();
  QString DesktopIdForWindow(const WindowInfo& info) const;
  Entry MakeEntry(const QString& desktop_id) const;
  /// Docked ids whose desktop file is installed. The setting keeps the
  /// others, so an app that comes back is docked again.
  QStringList InstalledDockedApps() const;
  int RowOfKey(const QString& key) const;
  int RowOfWindow(WindowId id) const;
  void EmitRowChanged(int row);
  void RemoveRowIfIdle(int row);
  void StartApp(int row);

  void OnWindowUpdated(const WindowInfo& info);
  void OnWindowRemoved(WindowId id);

  DockSettings* settings_;
  WindowTracker* tracker_;
  GAppInfoMonitor* app_monitor_ = nullptr;

  QList<Entry> entries_;
  QHash<WindowId, WindowInfo> windows_;
  /// Lower-cased StartupWMClass or desktop file base name to desktop id.
  QHash<QString, QString> app_index_;
};

}  // namespace dock

#endif  // SRC_DOCK_TASK_MODEL_H_
