// SPDX-License-Identifier: GPL-3.0-or-later

// GLib headers use "signals" as an identifier: include them before Qt's.
#include <gio/gdesktopappinfo.h>
#include <gio/gio.h>

#include "src/dock/task_model.h"

#include <algorithm>

#include <QFile>
#include <QFileInfo>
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
    if (!result.isEmpty()) {
      return result;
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
  connect(tracker_, &WindowTracker::WindowUpdated, this,
    &TaskModel::OnWindowUpdated);
  connect(tracker_, &WindowTracker::WindowRemoved, this,
    &TaskModel::OnWindowRemoved);
  connect(tracker_, &WindowTracker::CanCaptureChanged, this,
    &TaskModel::CanPreviewChanged);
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
  for (GList* it = apps; it != nullptr; it = it->next) {
    if (!G_IS_DESKTOP_APP_INFO(it->data)) {
      continue;
    }
    const char* wm_class = g_desktop_app_info_get_startup_wm_class(
      G_DESKTOP_APP_INFO(it->data));
    if (wm_class != nullptr && *wm_class != '\0') {
      app_index_.insert(QString::fromUtf8(wm_class).toLower(),
        QString::fromUtf8(g_app_info_get_id(G_APP_INFO(it->data))));
    }
  }
  g_list_free_full(apps, g_object_unref);
}

TaskModel::Entry TaskModel::MakeEntry(const QString& desktop_id) const {
  Entry entry;
  entry.key = desktop_id;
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

  windows_.clear();
  for (const WindowInfo& info : tracker_->Windows()) {
    OnWindowUpdated(info);
  }
  emit CountChanged();
}

void TaskModel::SyncDocked() {
  const QStringList docked = InstalledDockedApps();

  QList<Entry> next;
  for (const QString& id : docked) {
    const int row = RowOfKey(id);
    Entry entry = row >= 0 ? entries_[row] : MakeEntry(id);
    entry.docked = true;
    next.append(entry);
  }
  for (const Entry& entry : entries_) {
    if (!docked.contains(entry.key) && !entry.windows.isEmpty()) {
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
    if (!entries_.isEmpty()) {
      emit dataChanged(index(0), index(Count() - 1), {DockedRole});
    }
    return;
  }

  beginResetModel();
  entries_ = next;
  endResetModel();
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
  const bool known = windows_.contains(info.id);
  windows_.insert(info.id, info);

  int row = known ? RowOfWindow(info.id) : -1;
  if (row < 0) {
    const QString desktop_id = DesktopIdForWindow(info);
    const QString key = !desktop_id.isEmpty() ? desktop_id
      : QLatin1String(kWindowKeyPrefix) + info.app_ids.value(0);
    row = RowOfKey(key);

    if (row < 0) {
      Entry entry;
      if (!desktop_id.isEmpty()) {
        entry = MakeEntry(desktop_id);
      } else {
        entry.key = key;
        entry.name = info.app_ids.value(0, info.title);
        entry.icon_name = info.app_ids.isEmpty()
          ? QString::fromLatin1(kFallbackIcon) : info.app_ids.first().toLower();
      }
      row = Count();
      beginInsertRows({}, row, row);
      entries_.append(entry);
      endInsertRows();
      emit CountChanged();
    }
    entries_[row].windows.append(info.id);
    entries_[row].launching = false;
  }

  if (info.active) {
    entries_[row].last_active = info.id;
  }
  EmitRowChanged(row);
}

void TaskModel::OnWindowRemoved(WindowId id) {
  windows_.remove(id);
  const int row = RowOfWindow(id);
  if (row < 0) {
    return;
  }
  Entry& entry = entries_[row];
  entry.windows.removeOne(id);
  if (entry.last_active == id) {
    entry.last_active = 0;
  }
  RemoveRowIfIdle(row);
}

void TaskModel::StartApp(int row, GList* uris) {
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
  if (!g_app_info_launch_uris(G_APP_INFO(app), uris, context, &error)) {
    LOG(WARNING) << "Failed to launch " << desktop_id.toStdString() << ": "
                 << (error != nullptr ? error->message : "unknown error");
    g_clear_error(&error);
  } else {
    entries_[row].launching = true;
    EmitRowChanged(row);
    QTimer::singleShot(kLaunchTimeoutMs, this, [this, desktop_id]() {
      const int current = RowOfKey(desktop_id);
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
}

void TaskModel::saveOrder() {
  QStringList apps;
  for (const Entry& entry : entries_) {
    if (entry.docked) {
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
    if (entry.docked) {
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
