// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

// GLib headers use "signals" as an identifier: include them before Qt's.
#include <gio/gdesktopappinfo.h>
#include <gio/gio.h>

#include "src/dock/task_model.h"

#include <signal.h>
#include <unistd.h>

#include <algorithm>

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QSet>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>

#include "absl/log/log.h"
#include "src/dock/dock_settings.h"

namespace dock {
namespace {

constexpr char kDesktopSuffix[] = ".desktop";
constexpr char kWindowKeyPrefix[] = "window:";
constexpr char kFallbackIcon[] = "application-x-desktop";
// How long the launch animation may run before a window shows up.
constexpr int kLaunchTimeoutMs = 6000;

// The window managers that lay out a group of windows: gxde-kwin's
// effect on X11, taking window ids, and flakewm on Wayland, taking the
// uuids it lists with the windows' application ids and processes.
constexpr char kKWinPresentService[] = "org.kde.KWin.PresentWindows";
constexpr char kKWinPresentPath[] = "/org/kde/KWin/PresentWindows";
constexpr char kKWinPresentInterface[] = "org.kde.KWin.PresentWindows";
constexpr char kFlakeService[] = "com.kylin.Wlcom";
constexpr char kFlakeViewPath[] = "/com/kylin/Wlcom/View";
constexpr char kFlakeViewInterface[] = "com.kylin.Wlcom.View";

bool OnX11() {
  return QGuiApplication::platformName() == QLatin1String("xcb");
}

bool ServiceRunning(const char* service) {
  const QDBusConnectionInterface* bus =
    QDBusConnection::sessionBus().interface();
  return bus != nullptr && bus->isServiceRegistered(QLatin1String(service));
}

void KillAll(const QList<quint32>& pids) {
  const auto self = static_cast<quint32>(getpid());
  for (const quint32 pid : QSet<quint32>(pids.begin(), pids.end())) {
    // Never init, nor the dock itself.
    if (pid > 1 && pid != self) {
      kill(static_cast<pid_t>(pid), SIGKILL);
    }
  }
}

QString StripDesktopSuffix(QString id) {
  if (id.endsWith(QLatin1String(kDesktopSuffix))) {
    id.chop(static_cast<int>(sizeof(kDesktopSuffix)) - 1);
  }
  return id;
}

/// The icon as a theme icon name or an absolute file path.
QString IconNameOf(GAppInfo* app) {
  GIcon* icon = g_app_info_get_icon(app);
  if (icon == nullptr) {
    return QString::fromLatin1(kFallbackIcon);
  }
  if (G_IS_THEMED_ICON(icon)) {
    const gchar* const* names = g_themed_icon_get_names(G_THEMED_ICON(icon));
    if (names != nullptr && names[0] != nullptr) {
      return QString::fromUtf8(names[0]);
    }
  } else if (G_IS_FILE_ICON(icon)) {
    gchar* path = g_file_get_path(g_file_icon_get_file(G_FILE_ICON(icon)));
    const QString result = QString::fromUtf8(path);
    g_free(path);
    if (!result.isEmpty() && QFileInfo::exists(result)) {
      return result;
    }
    // A path that is not there, as one meant inside a container, may still
    // name a theme icon.
    const QString name = QFileInfo(result).completeBaseName();
    if (!name.isEmpty() && QIcon::hasThemeIcon(name)) {
      return name;
    }
  }
  return QString::fromLatin1(kFallbackIcon);
}

/// The desktop file a process was started from, as GIO records it in the
/// environment of the apps it launches.
QString LaunchedDesktopFileOf(quint32 pid) {
  if (pid == 0) {
    return {};
  }
  QFile environ(QStringLiteral("/proc/%1/environ").arg(pid));
  if (!environ.open(QIODevice::ReadOnly)) {
    return {};
  }

  QString desktop_file;
  quint32 launched_pid = 0;
  for (const QByteArray& variable : environ.readAll().split('\0')) {
    if (variable.startsWith("GIO_LAUNCHED_DESKTOP_FILE=")) {
      desktop_file = QString::fromLocal8Bit(variable.mid(26));
    } else if (variable.startsWith("GIO_LAUNCHED_DESKTOP_FILE_PID=")) {
      launched_pid = variable.mid(30).toUInt();
    }
  }
  // Children inherit the variables; only the launched process itself counts.
  return launched_pid == pid ? QFileInfo(desktop_file).fileName() : QString();
}

}  // namespace

TaskModel::TaskModel(DockSettings* settings, WindowTracker* tracker,
    QObject* parent)
    : QAbstractListModel(parent), settings_(settings), tracker_(tracker) {
  RebuildAppIndex();
  app_monitor_ = g_app_info_monitor_get();
  g_signal_connect(app_monitor_, "changed",
    G_CALLBACK(&TaskModel::OnAppsChanged), this);

  ResetEntries();

  connect(settings_, &DockSettings::DockedAppsChanged, this,
    &TaskModel::SyncDocked);
  connect(settings_, &DockSettings::WindowSplitChanged, this,
    &TaskModel::ResetEntries);
  connect(tracker_, &WindowTracker::WindowUpdated, this,
    &TaskModel::OnWindowUpdated);
  connect(tracker_, &WindowTracker::WindowRemoved, this,
    &TaskModel::OnWindowRemoved);
  connect(tracker_, &WindowTracker::CanCaptureChanged, this,
    &TaskModel::CanPreviewChanged);
  connect(settings_, &DockSettings::CurrentWorkspaceOnlyChanged, this,
    &TaskModel::SyncShownWindows);
  connect(tracker_, &WindowTracker::CurrentWorkspaceChanged, this,
    &TaskModel::OnWorkspaceChanged);
}

TaskModel::~TaskModel() {
  g_signal_handlers_disconnect_by_data(app_monitor_, this);
  g_object_unref(app_monitor_);
}

int TaskModel::rowCount(const QModelIndex& parent) const {
  return parent.isValid() ? 0 : Count();
}

QHash<int, QByteArray> TaskModel::roleNames() const {
  return {
    {KeyRole, "key"},
    {NameRole, "name"},
    {IconNameRole, "iconName"},
    {TitleRole, "title"},
    {DockedRole, "docked"},
    {WindowCountRole, "windowCount"},
    {ActiveRole, "active"},
    {AttentionRole, "attention"},
    {LaunchingRole, "launching"},
    {WindowsRole, "windows"},
    {SplitRole, "split"},
  };
}

QVariant TaskModel::data(const QModelIndex& index, int role) const {
  if (!checkIndex(index, CheckIndexOption::IndexIsValid)) {
    return {};
  }
  const Entry& entry = entries_[index.row()];

  switch (role) {
    case KeyRole:
      return entry.key;
    case NameRole:
      return entry.name;
    case IconNameRole:
      return entry.icon_name;
    case TitleRole: {
      const WindowId id = entry.last_active != 0 ? entry.last_active
        : entry.windows.value(0, 0);
      const QString title = windows_.value(id).title;
      return title.isEmpty() ? entry.name : title;
    }
    case DockedRole:
      return entry.docked;
    case WindowCountRole:
      return static_cast<int>(entry.windows.size());
    case ActiveRole:
      return std::any_of(entry.windows.begin(), entry.windows.end(),
        [this](WindowId id) { return windows_.value(id).active; });
    case AttentionRole:
      return std::any_of(entry.windows.begin(), entry.windows.end(),
        [this](WindowId id) { return windows_.value(id).demands_attention; });
    case LaunchingRole:
      return entry.launching;
    case SplitRole:
      return entry.key != entry.group;
    case WindowsRole: {
      QVariantList list;
      for (WindowId id : entry.windows) {
        const WindowInfo info = windows_.value(id);
        list.append(QVariantMap{
          {QStringLiteral("id"), QVariant::fromValue<qulonglong>(id)},
          {QStringLiteral("title"), info.title},
          {QStringLiteral("active"), info.active},
          {QStringLiteral("attention"), info.demands_attention},
        });
      }
      return list;
    }
    default:
      return {};
  }
}

void TaskModel::OnAppsChanged(GAppInfoMonitor*, void* self) {
  auto* that = static_cast<TaskModel*>(self);
  that->RebuildAppIndex();
  // Docked apps may have been installed or removed.
  that->SyncDocked();
  for (Entry& entry : that->entries_) {
    if (!entry.desktop_id.isEmpty()) {
      const Entry fresh = that->MakeEntry(entry.desktop_id);
      entry.name = fresh.name;
      entry.icon_name = fresh.icon_name;
    }
  }
  if (!that->entries_.isEmpty()) {
    emit that->dataChanged(that->index(0), that->index(that->Count() - 1),
      {NameRole, IconNameRole, TitleRole});
  }
}

void TaskModel::RebuildAppIndex() {
  app_index_.clear();
  GList* apps = g_app_info_get_all();

  // Base names first, so the explicit StartupWMClass wins a collision.
  for (GList* it = apps; it != nullptr; it = it->next) {
    const QString id = QString::fromUtf8(
      g_app_info_get_id(G_APP_INFO(it->data)));
    const QString base = StripDesktopSuffix(id).toLower();
    if (!app_index_.contains(base)) {
      app_index_.insert(base, id);
    }
  }
  // Several desktop files may claim one StartupWMClass, as a wrapper's
  // copy of an app's own: the first claim stands, unless a later file is
  // named after the class itself.
  QSet<QString> claimed;
  for (GList* it = apps; it != nullptr; it = it->next) {
    if (!G_IS_DESKTOP_APP_INFO(it->data)) {
      continue;
    }
    const char* wm_class = g_desktop_app_info_get_startup_wm_class(
      G_DESKTOP_APP_INFO(it->data));
    if (wm_class == nullptr || *wm_class == '\0') {
      continue;
    }
    const QString key = QString::fromUtf8(wm_class).toLower();
    const QString id = QString::fromUtf8(g_app_info_get_id(G_APP_INFO(it->data)));
    if (claimed.contains(key) && StripDesktopSuffix(id).toLower() != key) {
      continue;
    }
    claimed.insert(key);
    app_index_.insert(key, id);
  }
  g_list_free_full(apps, g_object_unref);
}

TaskModel::Entry TaskModel::MakeEntry(const QString& desktop_id) const {
  Entry entry;
  entry.key = desktop_id;
  entry.group = desktop_id;
  entry.desktop_id = desktop_id;
  entry.name = StripDesktopSuffix(desktop_id);
  entry.icon_name = QString::fromLatin1(kFallbackIcon);

  GDesktopAppInfo* app = g_desktop_app_info_new(desktop_id.toUtf8().constData());
  if (app != nullptr) {
    entry.name = QString::fromUtf8(
      g_app_info_get_display_name(G_APP_INFO(app)));
    entry.icon_name = IconNameOf(G_APP_INFO(app));
    g_object_unref(app);
  }
  return entry;
}

QStringList TaskModel::InstalledDockedApps() const {
  QStringList installed;
  for (const QString& id : settings_->DockedApps()) {
    if (app_index_.contains(StripDesktopSuffix(id).toLower())) {
      installed.append(id);
    }
  }
  return installed;
}

QString TaskModel::DesktopIdForWindow(const WindowInfo& info) const {
  const QString launched = LaunchedDesktopFileOf(info.pid);
  if (!launched.isEmpty() && app_index_.contains(
      StripDesktopSuffix(launched).toLower())) {
    return launched;
  }

  for (const QString& app_id : info.app_ids) {
    const QString key = app_id.toLower();
    auto it = app_index_.constFind(key);
    if (it != app_index_.constEnd()) {
      return *it;
    }
    // Some apps report their binary name with spaces or a reverse-DNS
    // prefix the desktop file does not carry.
    it = app_index_.constFind(QString(key).replace(QLatin1Char(' '),
      QLatin1Char('-')));
    if (it != app_index_.constEnd()) {
      return *it;
    }
    it = app_index_.constFind(key.section(QLatin1Char('.'), -1));
    if (it != app_index_.constEnd()) {
      return *it;
    }
  }
  return {};
}

void TaskModel::ResetEntries() {
  beginResetModel();
  entries_.clear();
  for (const QString& id : InstalledDockedApps()) {
    Entry entry = MakeEntry(id);
    entry.docked = true;
    entries_.append(entry);
  }
  endResetModel();

  // Those known already keep their order.
  for (const WindowInfo& info : tracker_->Windows()) {
    if (!windows_.contains(info.id)) {
      appeared_.append(info.id);
    }
    windows_.insert(info.id, info);
  }
  SyncShownWindows();
  emit CountChanged();
}

void TaskModel::SyncDocked() {
  const QStringList docked = InstalledDockedApps();

  // An app split into several entries keeps them together, in order.
  QList<Entry> next;
  for (const QString& id : docked) {
    bool found = false;
    for (const Entry& existing : entries_) {
      if (existing.group == id) {
        Entry entry = existing;
        entry.docked = true;
        next.append(entry);
        found = true;
      }
    }
    if (!found) {
      Entry entry = MakeEntry(id);
      entry.docked = true;
      next.append(entry);
    }
  }
  for (const Entry& entry : entries_) {
    if (!docked.contains(entry.group) && !entry.windows.isEmpty()) {
      Entry running = entry;
      running.docked = false;
      next.append(running);
    }
  }

  // Most changes, such as our own saveOrder, leave the rows as they are:
  // then keep the delegates instead of rebuilding them all.
  const bool same_rows = next.size() == entries_.size() &&
    std::equal(next.begin(), next.end(), entries_.begin(),
      [](const Entry& a, const Entry& b) { return a.key == b.key; });
  if (same_rows) {
    entries_ = next;
    RememberRunningOrder();
    if (!entries_.isEmpty()) {
      emit dataChanged(index(0), index(Count() - 1), {DockedRole});
    }
    return;
  }

  beginResetModel();
  entries_ = next;
  endResetModel();
  RememberRunningOrder();
  emit CountChanged();
}

int TaskModel::RowOfKey(const QString& key) const {
  for (int row = 0; row < Count(); ++row) {
    if (entries_[row].key == key) {
      return row;
    }
  }
  return -1;
}

int TaskModel::FirstRowOfGroup(const QString& group) const {
  for (int row = 0; row < Count(); ++row) {
    if (entries_[row].group == group) {
      return row;
    }
  }
  return -1;
}

int TaskModel::LastRowOfGroup(const QString& group) const {
  for (int row = Count() - 1; row >= 0; --row) {
    if (entries_[row].group == group) {
      return row;
    }
  }
  return -1;
}

QString TaskModel::SplitKey(const QString& group, WindowId id) {
  return group + QLatin1Char('#') + QString::number(id);
}

int TaskModel::RowOfWindow(WindowId id) const {
  for (int row = 0; row < Count(); ++row) {
    if (entries_[row].windows.contains(id)) {
      return row;
    }
  }
  return -1;
}

void TaskModel::EmitRowChanged(int row) {
  const QModelIndex changed = index(row);
  emit dataChanged(changed, changed);
}

void TaskModel::RemoveRowIfIdle(int row) {
  const Entry& entry = entries_[row];
  if (entry.docked || !entry.windows.isEmpty() || entry.launching) {
    EmitRowChanged(row);
    return;
  }
  beginRemoveRows({}, row, row);
  entries_.removeAt(row);
  endRemoveRows();
  emit CountChanged();
}

void TaskModel::OnWindowUpdated(const WindowInfo& info) {
  if (!windows_.contains(info.id)) {
    appeared_.append(info.id);
  }
  windows_.insert(info.id, info);
  if (IsShown(info)) {
    ShowWindow(info);
  } else {
    HideWindow(info.id);
  }
}

void TaskModel::OnWorkspaceChanged() {
  for (const WindowInfo& info : tracker_->Windows()) {
    if (windows_.contains(info.id)) {
      windows_.insert(info.id, info);
    }
  }
  SyncShownWindows();
  emit HasWorkspacesChanged();
}

bool TaskModel::IsShown(const WindowInfo& info) const {
  return info.on_current_workspace || !settings_->CurrentWorkspaceOnly();
}

void TaskModel::SyncShownWindows() {
  // First those that come: an app with windows on both workspaces then
  // keeps its entry.
  for (const WindowId id : appeared_) {
    const WindowInfo info = windows_.value(id);
    if (IsShown(info) && RowOfWindow(id) < 0) {
      ShowWindow(info);
    }
  }
  for (const WindowId id : appeared_) {
    if (!IsShown(windows_.value(id))) {
      HideWindow(id);
    }
  }
}

int TaskModel::RowForRunning(const QString& group) const {
  const auto place = running_order_.indexOf(group);
  if (place >= 0) {
    for (int row = 0; row < Count(); ++row) {
      if (!entries_[row].docked
          && running_order_.indexOf(entries_[row].group) > place) {
        return row;
      }
    }
  }
  return Count();
}

void TaskModel::RememberRunningOrder() {
  QStringList shown;
  for (const Entry& entry : entries_) {
    if (!entry.docked && !shown.contains(entry.group)) {
      shown.append(entry.group);
    }
  }
  // The groups shown share out their places anew; the others keep theirs.
  qsizetype next = 0;
  for (QString& group : running_order_) {
    if (shown.contains(group)) {
      group = shown[next++];
    }
  }
  running_order_ += shown.mid(next);
}

void TaskModel::ShowWindow(const WindowInfo& info) {
  int row = RowOfWindow(info.id);
  if (row < 0) {
    const QString desktop_id = DesktopIdForWindow(info);
    const QString group = !desktop_id.isEmpty() ? desktop_id
      : QLatin1String(kWindowKeyPrefix) + info.app_ids.value(0);
    const bool split = settings_->WindowSplit();
    const int first = FirstRowOfGroup(group);
    // Split, a window takes the app's entry only while it has no window,
    // as a docked app's has before it starts.
    row = first;
    if (split && first >= 0 && !entries_[first].windows.isEmpty()) {
      row = -1;
    }

    if (row < 0) {
      Entry entry;
      if (!desktop_id.isEmpty()) {
        entry = MakeEntry(desktop_id);
      } else {
        entry.key = group;
        entry.group = group;
        entry.name = info.app_ids.value(0, info.title);
        entry.icon_name = info.app_ids.isEmpty()
          ? QString::fromLatin1(kFallbackIcon) : info.app_ids.first().toLower();
      }
      // A split window goes after the app's other windows.
      row = first >= 0 ? LastRowOfGroup(group) + 1 : RowForRunning(group);
      if (first >= 0) {
        entry.docked = entries_[first].docked;
      }
      beginInsertRows({}, row, row);
      entries_.insert(row, entry);
      endInsertRows();
      RememberRunningOrder();
      emit CountChanged();
    }
    if (split) {
      entries_[row].key = SplitKey(group, info.id);
      // The window that was being waited for has come.
      for (Entry& entry : entries_) {
        if (entry.group == group) {
          entry.launching = false;
        }
      }
    }
    entries_[row].windows.append(info.id);
    groups_.insert(info.id, group);
    entries_[row].launching = false;
  }

  if (info.active) {
    entries_[row].last_active = info.id;
  }
  EmitRowChanged(row);
}

void TaskModel::OnWindowRemoved(WindowId id) {
  windows_.remove(id);
  appeared_.removeOne(id);
  HideWindow(id);
  // An app that is started again goes to the end.
  const QString group = groups_.take(id);
  if (!groups_.values().contains(group)) {
    running_order_.removeOne(group);
  }
}

void TaskModel::HideWindow(WindowId id) {
  const int row = RowOfWindow(id);
  if (row < 0) {
    return;
  }
  Entry& entry = entries_[row];
  entry.windows.removeOne(id);
  if (entry.last_active == id) {
    entry.last_active = 0;
  }
  if (settings_->WindowSplit()) {
    const QString group = entry.group;
    const bool alone = FirstRowOfGroup(group) == row
                       && LastRowOfGroup(group) == row;
    if (!alone) {
      // Another entry still shows the app.
      beginRemoveRows({}, row, row);
      entries_.removeAt(row);
      endRemoveRows();
      emit CountChanged();
      return;
    }
    // The last window: a docked app's entry stays, as the app.
    entry.key = group;
  }
  RemoveRowIfIdle(row);
}

void TaskModel::StartApp(int row, GList* uris, const QString& action) {
  const QString desktop_id = entries_[row].desktop_id;
  if (desktop_id.isEmpty()) {
    return;
  }

  GDesktopAppInfo* app = g_desktop_app_info_new(desktop_id.toUtf8().constData());
  if (app == nullptr) {
    LOG(WARNING) << "No desktop file for " << desktop_id.toStdString() << ".";
    return;
  }
  GAppLaunchContext* context = g_app_launch_context_new();
  GError* error = nullptr;
  if (!action.isEmpty()) {
    // Reports no failure of its own.
    g_desktop_app_info_launch_action(app, action.toUtf8().constData(),
                                     context);
  }
  if (action.isEmpty()
      && !g_app_info_launch_uris(G_APP_INFO(app), uris, context, &error)) {
    LOG(WARNING) << "Failed to launch " << desktop_id.toStdString() << ": "
                 << (error != nullptr ? error->message : "unknown error");
    g_clear_error(&error);
  } else {
    entries_[row].launching = true;
    EmitRowChanged(row);
    QTimer::singleShot(kLaunchTimeoutMs, this, [this, desktop_id]() {
      const int current = FirstRowOfGroup(desktop_id);
      if (current >= 0 && entries_[current].launching) {
        entries_[current].launching = false;
        RemoveRowIfIdle(current);
      }
    });
  }
  g_object_unref(context);
  g_object_unref(app);
}

void TaskModel::activate(int row) {
  if (row < 0 || row >= Count()) {
    return;
  }
  const Entry& entry = entries_[row];
  if (entry.windows.isEmpty()) {
    StartApp(row);
    return;
  }

  const auto active = std::find_if(entry.windows.begin(), entry.windows.end(),
    [this](WindowId id) { return windows_.value(id).active; });
  if (active == entry.windows.end()) {
    tracker_->Activate(entry.last_active != 0 ? entry.last_active
                                              : entry.windows.first());
  } else if (entry.windows.size() == 1) {
    tracker_->Minimize(*active);
  } else {
    // Several windows: each click raises the next one.
    const auto next = std::next(active) == entry.windows.end()
      ? entry.windows.begin() : std::next(active);
    tracker_->Activate(*next);
  }
}

void TaskModel::launch(int row) {
  if (row >= 0 && row < Count()) {
    StartApp(row);
  }
}

QVariantList TaskModel::actionsOf(int row) const {
  QVariantList actions;
  if (row < 0 || row >= Count() || entries_[row].desktop_id.isEmpty()) {
    return actions;
  }
  GDesktopAppInfo* app =
    g_desktop_app_info_new(entries_[row].desktop_id.toUtf8().constData());
  if (app == nullptr) {
    return actions;
  }
  for (const gchar* const* action = g_desktop_app_info_list_actions(app);
       action != nullptr && *action != nullptr; ++action) {
    gchar* name = g_desktop_app_info_get_action_name(app, *action);
    actions.append(QVariantMap{
      {QStringLiteral("id"), QString::fromUtf8(*action)},
      {QStringLiteral("name"), QString::fromUtf8(name)},
    });
    g_free(name);
  }
  g_object_unref(app);
  return actions;
}

void TaskModel::launchAction(int row, const QString& action) {
  if (row >= 0 && row < Count() && !action.isEmpty()) {
    StartApp(row, nullptr, action);
  }
}

QStringList TaskModel::AppIdsOf(int row) const {
  QStringList ids;
  for (const WindowId id : entries_[row].windows) {
    for (const QString& app_id : windows_.value(id).app_ids) {
      if (!app_id.isEmpty() && !ids.contains(app_id, Qt::CaseInsensitive)) {
        ids.append(app_id);
      }
    }
  }
  return ids;
}

void TaskModel::QueryCompositorWindows(const QStringList& app_ids,
    std::function<void(const QStringList&, const QList<quint32>&)> then) {
  const QDBusMessage call = QDBusMessage::createMethodCall(
    QLatin1String(kFlakeService), QLatin1String(kFlakeViewPath),
    QLatin1String(kFlakeViewInterface), QStringLiteral("ListAllViews"));
  auto* watcher = new QDBusPendingCallWatcher(
    QDBusConnection::sessionBus().asyncCall(call), this);
  connect(watcher, &QDBusPendingCallWatcher::finished, this,
          [app_ids, then](QDBusPendingCallWatcher* finished) {
    finished->deleteLater();
    const QDBusMessage reply = finished->reply();
    if (reply.type() != QDBusMessage::ReplyMessage
        || reply.arguments().isEmpty()) {
      return;
    }
    // a(ssi): application id, uuid and process of every window.
    const auto views = reply.arguments().first().value<QDBusArgument>();
    QStringList uuids;
    QList<quint32> pids;
    views.beginArray();
    while (!views.atEnd()) {
      QString app_id;
      QString uuid;
      int pid = 0;
      views.beginStructure();
      views >> app_id >> uuid >> pid;
      views.endStructure();
      if (app_ids.contains(app_id, Qt::CaseInsensitive)) {
        uuids.append(uuid);
        if (pid > 0) {
          pids.append(static_cast<quint32>(pid));
        }
      }
    }
    views.endArray();
    then(uuids, pids);
  });
}

bool TaskModel::presentWindows(int row) {
  if (row < 0 || row >= Count() || entries_[row].windows.isEmpty()) {
    return false;
  }
  if (OnX11()) {
    if (!ServiceRunning(kKWinPresentService)) {
      return false;
    }
    QStringList ids;
    for (const WindowId id : entries_[row].windows) {
      ids.append(QString::number(id));
    }
    QDBusMessage call = QDBusMessage::createMethodCall(
      QLatin1String(kKWinPresentService), QLatin1String(kKWinPresentPath),
      QLatin1String(kKWinPresentInterface), QStringLiteral("presentWindows"));
    call << ids;
    QDBusConnection::sessionBus().asyncCall(call);
    return true;
  }
  if (!ServiceRunning(kFlakeService)) {
    return false;
  }
  const auto present = [](const QStringList& uuids, const QList<quint32>&) {
    if (uuids.isEmpty()) {
      return;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(
      QLatin1String(kFlakeService), QLatin1String(kFlakeViewPath),
      QLatin1String(kFlakeViewInterface), QStringLiteral("PresentWindows"));
    call << uuids;
    QDBusConnection::sessionBus().asyncCall(call);
  };
  // The application id alone would bring in windows the entry leaves out,
  // such as those on other workspaces.
  QStringList uuids;
  for (const WindowId id : entries_[row].windows) {
    if (const QString uuid = windows_.value(id).uuid; !uuid.isEmpty()) {
      uuids.append(uuid);
    }
  }
  if (!uuids.isEmpty()) {
    present(uuids, {});
  } else {
    QueryCompositorWindows(AppIdsOf(row), present);
  }
  return true;
}

void TaskModel::forceQuit(int row) {
  if (row < 0 || row >= Count()) {
    return;
  }
  QList<quint32> pids;
  for (const WindowId id : entries_[row].windows) {
    if (const quint32 pid = windows_.value(id).pid; pid != 0) {
      pids.append(pid);
    }
  }
  if (!pids.isEmpty()) {
    KillAll(pids);
    return;
  }
  // Wayland toplevels carry no process: flakewm knows them.
  if (!OnX11() && ServiceRunning(kFlakeService)) {
    QueryCompositorWindows(AppIdsOf(row),
        [](const QStringList&, const QList<quint32>& found) {
      KillAll(found);
    });
  }
}

void TaskModel::closeAll(int row) {
  if (row < 0 || row >= Count()) {
    return;
  }
  for (WindowId id : entries_[row].windows) {
    tracker_->Close(id);
  }
}

void TaskModel::setDocked(int row, bool docked) {
  if (row < 0 || row >= Count() || entries_[row].desktop_id.isEmpty()) {
    return;
  }
  QStringList apps = settings_->DockedApps();
  const QString& id = entries_[row].desktop_id;
  if (docked && !apps.contains(id)) {
    apps.append(id);
  } else if (!docked) {
    apps.removeAll(id);
  }
  settings_->SetDockedApps(apps);
}

void TaskModel::activateWindow(qulonglong id) {
  if (windows_.contains(id)) {
    tracker_->Activate(id);
  }
}

void TaskModel::closeWindow(qulonglong id) {
  if (windows_.contains(id)) {
    tracker_->Close(id);
  }
}

bool TaskModel::canMove(int from, int to) const {
  return from >= 0 && from < Count() && to >= 0 && to < Count() &&
         entries_[from].docked == entries_[to].docked;
}

void TaskModel::move(int from, int to) {
  if (from == to || !canMove(from, to)) {
    return;
  }
  // beginMoveRows wants the row the entry goes before, as counted before
  // the move.
  beginMoveRows({}, from, from, {}, to > from ? to + 1 : to);
  entries_.move(from, to);
  endMoveRows();
  RememberRunningOrder();
}

void TaskModel::saveOrder() {
  QStringList apps;
  for (const Entry& entry : entries_) {
    // A split app has an entry per window.
    if (entry.docked && !apps.contains(entry.desktop_id)) {
      apps.append(entry.desktop_id);
    }
  }
  // Docked apps that are not installed keep their place in the setting.
  for (const QString& id : settings_->DockedApps()) {
    if (!apps.contains(id)) {
      apps.append(id);
    }
  }
  if (apps != settings_->DockedApps()) {
    settings_->SetDockedApps(apps);
  }
}

QString TaskModel::desktopIdOf(const QString& path_or_url) const {
  QString path = path_or_url.trimmed();
  if (path.startsWith(QLatin1String("file:"))) {
    path = QUrl(path).toLocalFile();
  }
  if (!path.endsWith(QLatin1String(kDesktopSuffix))) {
    return {};
  }
  // Only apps installed in an applications directory have an id that the
  // docked-apps setting can name.
  GDesktopAppInfo* app =
    g_desktop_app_info_new_from_filename(path.toUtf8().constData());
  if (app == nullptr) {
    return {};
  }
  const char* id = g_app_info_get_id(G_APP_INFO(app));
  QString result = id != nullptr ? QString::fromUtf8(id) : QString();
  if (result.isEmpty()) {
    result = QFileInfo(path).fileName();
    GDesktopAppInfo* installed =
      g_desktop_app_info_new(result.toUtf8().constData());
    if (installed == nullptr) {
      result.clear();
    } else {
      g_object_unref(installed);
    }
  }
  g_object_unref(app);
  return result;
}

void TaskModel::dockAt(const QString& desktop_id, int row) {
  if (desktop_id.isEmpty()) {
    return;
  }
  QStringList docked;
  for (const Entry& entry : entries_) {
    if (entry.docked && !docked.contains(entry.desktop_id)) {
      docked.append(entry.desktop_id);
    }
  }
  docked.removeAll(desktop_id);
  docked.insert(qBound(0, row, static_cast<int>(docked.size())), desktop_id);
  for (const QString& id : settings_->DockedApps()) {
    if (!docked.contains(id)) {
      docked.append(id);
    }
  }
  settings_->SetDockedApps(docked);
}

void TaskModel::openUrls(int row, const QStringList& urls) {
  if (row < 0 || row >= Count() || urls.isEmpty()) {
    return;
  }
  GList* uris = nullptr;
  for (const QString& url : urls) {
    uris = g_list_append(uris, g_strdup(url.toUtf8().constData()));
  }
  StartApp(row, uris);
  g_list_free_full(uris, g_free);
}

}  // namespace dock
