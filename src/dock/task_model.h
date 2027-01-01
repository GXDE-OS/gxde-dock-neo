// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_TASK_MODEL_H_
#define SRC_DOCK_TASK_MODEL_H_

#include <functional>

#include <QAbstractListModel>
#include <QHash>
#include <QList>
#include <QString>
#include <QVariant>

#include "src/dock/window_tracker/window_tracker.h"

typedef struct _GAppInfoMonitor GAppInfoMonitor;
typedef struct _GList GList;

namespace dock {

class DockSettings;

/**
 * @brief The app entries of the dock: docked apps first, in their saved
 *        order, then the running apps that are not docked.
 *
 * @details Windows are grouped into entries by desktop file. A window whose
 *          desktop file cannot be found gets an entry of its own, keyed by
 *          its app id.
 *          With DockSettings' currentWorkspaceOnly, windows on other
 *          workspaces are left out of the entries; docked apps are the same
 *          on every workspace.
 */
class TaskModel : public QAbstractListModel {
  Q_OBJECT
  Q_PROPERTY(int count READ Count NOTIFY CountChanged)
  /// Whether window previews can show the windows' contents.
  Q_PROPERTY(bool canPreview READ CanPreview NOTIFY CanPreviewChanged)
  /// Whether the session tells which workspace a window is on.
  Q_PROPERTY(bool hasWorkspaces READ HasWorkspaces
    NOTIFY HasWorkspacesChanged)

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
    /// The entry's windows, oldest first: maps of id, title, active and
    /// attention.
    WindowsRole,
    SplitRole,
  };
  Q_ENUM(Role)

  TaskModel(DockSettings* settings, WindowTracker* tracker,
    QObject* parent = nullptr);
  ~TaskModel() override;

  int rowCount(const QModelIndex& parent = {}) const override;
  QVariant data(const QModelIndex& index, int role) const override;
  QHash<int, QByteArray> roleNames() const override;

  int Count() const { return static_cast<int>(entries_.size()); }
  bool CanPreview() const { return tracker_->CanCapture(); }
  bool HasWorkspaces() const { return tracker_->HasWorkspaces(); }

  /// Left click: start the app, raise it, or minimize it when it is active.
  Q_INVOKABLE void activate(int row);
  /// Starts another instance, whatever is running.
  Q_INVOKABLE void launch(int row);
  Q_INVOKABLE void closeAll(int row);
  Q_INVOKABLE void setDocked(int row, bool docked);
  /// The actions the entry's desktop file offers, as in "New Private
  /// Window": a list of {id, name}.
  Q_INVOKABLE QVariantList actionsOf(int row) const;
  Q_INVOKABLE void launchAction(int row, const QString& action);
  /**
   * @brief Asks the window manager to lay out the entry's windows.
   *
   * @return False when no window manager here can, so that the dock shows
   *         the windows itself.
   */
  Q_INVOKABLE bool presentWindows(int row);
  /// Kills the processes of the entry's windows.
  Q_INVOKABLE void forceQuit(int row);
  /// The row of the entry with the key, or -1.
  Q_INVOKABLE int rowOf(const QString& key) const { return RowOfKey(key); }

  Q_INVOKABLE void activateWindow(qulonglong id);
  Q_INVOKABLE void closeWindow(qulonglong id);

  /// Whether a dragged entry may be moved from one row to the other:
  /// docked and running-only entries each keep to their own group.
  Q_INVOKABLE bool canMove(int from, int to) const;
  /// Moves an entry while it is dragged. Call saveOrder when the drag ends.
  Q_INVOKABLE void move(int from, int to);
  /// Stores the order of the docked entries.
  Q_INVOKABLE void saveOrder();

  /// The desktop id of a dragged .desktop file (a path or a file URL), or
  /// an empty string if it is none.
  Q_INVOKABLE QString desktopIdOf(const QString& path_or_url) const;
  /// Docks the app at the given row among the docked apps.
  Q_INVOKABLE void dockAt(const QString& desktop_id, int row);
  /// Opens the files with the entry's app.
  Q_INVOKABLE void openUrls(int row, const QStringList& urls);

 signals:
  void CountChanged();
  void CanPreviewChanged();
  void HasWorkspacesChanged();

 private:
  struct Entry {
    QString key;           // The group, or "<group>#<window>" when split.
    QString group;         // Desktop id, or "window:<app id>".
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
  /// The first and last rows of an app's entries: several when its windows
  /// are split. -1 when it has none.
  int FirstRowOfGroup(const QString& group) const;
  int LastRowOfGroup(const QString& group) const;
  static QString SplitKey(const QString& group, WindowId id);
  int RowOfWindow(WindowId id) const;
  void EmitRowChanged(int row);
  void RemoveRowIfIdle(int row);
  void StartApp(int row, GList* uris = nullptr, const QString& action = {});
  /// The application ids the entry's windows carry.
  QStringList AppIdsOf(int row) const;
  /**
   * @brief Asks flakewm for the uuids and processes of the windows whose
   *        application id is one of app_ids.
   *
   * @details A Wayland client gets neither from the toplevel protocols.
   *          Calls back only when the answer comes.
   */
  void QueryCompositorWindows(const QStringList& app_ids,
      std::function<void(const QStringList& uuids,
                         const QList<quint32>& pids)> then);

  void OnWindowUpdated(const WindowInfo& info);
  void OnWindowRemoved(WindowId id);
  /// Puts the windows of the workspace now shown in the entries, and takes
  /// the others out.
  void OnWorkspaceChanged();
  void SyncShownWindows();
  bool IsShown(const WindowInfo& info) const;
  /// Puts a window in its entry, which it may be in already.
  void ShowWindow(const WindowInfo& info);
  /// Takes a window out of its entry, if it is in one.
  void HideWindow(WindowId id);
  /// The row for a new entry of an app that is not docked.
  int RowForRunning(const QString& group) const;
  /// Takes the order of the running entries over into running_order_.
  void RememberRunningOrder();

  DockSettings* settings_;
  WindowTracker* tracker_;
  GAppInfoMonitor* app_monitor_ = nullptr;

  QList<Entry> entries_;
  /// Every window, on whatever workspace.
  QHash<WindowId, WindowInfo> windows_;
  /// The same windows in order of appearance.
  QList<WindowId> appeared_;
  /// The groups of the windows that have been in an entry.
  QHash<WindowId, QString> groups_;
  /// The groups that are not docked, in order, those with windows on other
  /// workspaces only included: they come back to their places.
  QStringList running_order_;
  /// Lower-cased StartupWMClass or desktop file base name to desktop id.
  QHash<QString, QString> app_index_;
};

}  // namespace dock

#endif  // SRC_DOCK_TASK_MODEL_H_
