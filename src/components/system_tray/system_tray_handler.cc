/*
 * system_tray_handler.cc
 * Copyright (C) 2027 CharOfString <root@charofstring.cc>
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

#include <QDir>
#include <QFileInfo>
#include <QSettings>
#include <QStandardPaths>

#include "absl/log/log.h"
#include "absl/strings/str_cat.h"

#include "src/components/system_tray/system_tray_handler.h"
#include "src/config_loader/system_tray/tray_config_handler.h"

namespace panel {
namespace frontend {

SystemTrayHandler::SystemTrayHandler(QObject* parent)
    : QAbstractListModel(parent) {
  LOG(INFO) << absl::StrCat("Initializing SystemTrayHandler...");
  expand_icon_on_left_ = loader::TrayConfigHandler()
    .IsExpandIconOnLeftHandSide();
  LoadArrangement();
  tray_handler_ = new backend::TrayHandler();
  QObject::connect(tray_handler_, &backend::TrayHandler::NewTrayIcon,
    this, &SystemTrayHandler::OnIconAdded);
  QObject::connect(tray_handler_, &backend::TrayHandler::TrayIconDeleted,
    this, &SystemTrayHandler::OnIconDeleted);
  tray_handler_->InitDataServer();
}

int SystemTrayHandler::rowCount(const QModelIndex& parent) const {
  if (parent.isValid()) return 0;
  return services_.size();
}

QVariant SystemTrayHandler::data(const QModelIndex& index, int role) const {
  if (!index.isValid() || index.row() < 0 || index.row() >= services_.size())
    return QVariant();

  const QString& service = services_.at(index.row());
  TrayIconItem* entry = entries_.value(service, nullptr);
  if (!entry) return QVariant();

  switch (role) {
    case ServiceRole:        return service;
    case RealServiceRole:    return entry->GetRealService();
    case TitleRole:          return entry->GetTitle();
    case AppIdRole:          return entry->GetAppId();
    case TooltipRole:        return entry->GetTooltip();
    case IsVisibleRole:      return entry->IsVisible();
    case IsConfigVisibleRole: return !user_hidden_.value(service, false);
    case NeedsAttentionRole: return entry->NeedsAttention();
    case IconRevisionRole:   return icon_revisions_.value(service, 0);
    case IconKeyRole:        return icon_keys_.value(service, -1);
    case KeyRole:            return KeyOf(service);
    case ContainedRole:      return contained_.contains(KeyOf(service));
    case HeldRole:           return held_.contains(KeyOf(service));
    default:                 return QVariant();
  }
}

QHash<int, QByteArray> SystemTrayHandler::roleNames() const {
  return {
    { ServiceRole,        "service"        },
    { RealServiceRole,    "real_service"   },
    { TitleRole,          "title"          },
    { AppIdRole,          "app_id"         },
    { TooltipRole,        "tooltip"        },
    { IsVisibleRole,       "is_visible"      },
    { IsConfigVisibleRole, "is_config_visible" },
    { NeedsAttentionRole,  "needs_attention" },
    { IconRevisionRole,   "icon_revision"  },
    { IconKeyRole,        "icon_key"       },
    { KeyRole,            "key"            },
    { ContainedRole,      "contained"      },
    { HeldRole,           "held"           },
  };
}

int SystemTrayHandler::hiddenActiveCount() const {
  int count = 0;
  for (const QString& service : services_) {
    if (user_hidden_.value(service, false)) {
      TrayIconItem* entry = entries_.value(service, nullptr);
      if (entry && entry->IsVisible()) ++count;
    }
  }
  return count;
}

QImage SystemTrayHandler::GetIconImage(int key) const {
  QReadLocker locker(&images_lock_);
  return icon_images_.value(key);
}

void SystemTrayHandler::Activate(const QString& service, int x, int y) {
  if (auto* e = entries_.value(service, nullptr)) e->Activate(x, y);
}

bool SystemTrayHandler::ContextMenu(const QString& service, int x, int y) {
  if (auto* e = entries_.value(service, nullptr)) return e->ContextMenu(x, y);
  return false;
}

void SystemTrayHandler::SecondaryActivate(
    const QString& service, int x, int y) {
  if (auto* e = entries_.value(service, nullptr)) e->SecondaryActivate(x, y);
}

void SystemTrayHandler::Scroll(const QString& service, int delta) {
  if (auto* e = entries_.value(service, nullptr)) e->Scroll(delta);
}

void SystemTrayHandler::activate(const QString& service, int x, int y) {
  Activate(service, x, y);
}

bool SystemTrayHandler::contextMenu(const QString& service, int x, int y) {
  return ContextMenu(service, x, y);
}

void SystemTrayHandler::menuEvent(const QString& service, int id,
    const QString& event) {
  if (auto* e = entries_.value(service, nullptr)) e->MenuEvent(id, event);
}

void SystemTrayHandler::secondaryActivate(
    const QString& service, int x, int y) {
  SecondaryActivate(service, x, y);
}

void SystemTrayHandler::scroll(const QString& service, int delta) {
  Scroll(service, delta);
}

void SystemTrayHandler::setExpandIconOnLeft(bool value) {
  if (expand_icon_on_left_ == value) return;
  expand_icon_on_left_ = value;
  loader::TrayConfigHandler().SetExpandIconOnLeftHandSide(value);
  emit expandIconOnLeftChanged();
}

void SystemTrayHandler::setConfigVisible(const QString& service, bool visible) {
  int row = IndexOf(service);
  if (row == -1) return;
  user_hidden_[service] = !visible;

  TrayIconItem* entry = entries_.value(service, nullptr);
  if (entry)
    loader::TrayConfigHandler().SetTrayIconVisible(entry->GetRealService(),
      visible);

  QModelIndex idx = index(row);
  emit dataChanged(idx, idx, {IsConfigVisibleRole});
  emit hiddenActiveCountChanged();
}

void SystemTrayHandler::OnIconAdded(const QString& service) {
  if (entries_.contains(service)) {
    LOG(WARNING) << absl::StrCat("OnIconAdded: '", service.toStdString(),
      "' already tracked, skipping.");
    return;
  }
  LOG(INFO) << absl::StrCat("OnIconAdded: '", service.toStdString(), "'.");

  int key = next_key_++;
  icon_keys_[service] = key;
  icon_revisions_[service] = 0;

  auto* entry = new TrayIconItem(service, this);

  // Load persisted visibility preference (default: visible).
  {
    const QString cfg_key = entry->GetRealService();
    bool visible = loader::TrayConfigHandler().IsTrayIconVisible(cfg_key);
    if (!visible) user_hidden_[service] = true;
  }

  // Cache initial icon image.
  {
    QWriteLocker locker(&images_lock_);
    icon_images_[key] = entry->GetImage();
  }

  // Wire up change signals. Use lambda to capture service name.
  QObject::connect(entry, &TrayIconItem::IconChanged, this,
    [this, service]() { OnEntryIconChanged(service); });
  QObject::connect(entry, &TrayIconItem::TooltipChanged, this,
    [this, service]() { OnEntryTooltipChanged(service); });
  QObject::connect(entry, &TrayIconItem::StatusChanged, this,
    [this, service]() { OnEntryStatusChanged(service); });
  QObject::connect(entry, &TrayIconItem::MenuFetched, this,
    [this, service](const QVariantList& items) {
      emit menuFetched(service, items);
    });

  // Apps built on Chromium share one id among all their icons; the title,
  // the app's name, tells them apart.
  QString config_key = entry->GetAppId();
  if (config_key.isEmpty())
    config_key = service;
  else if (!entry->GetTitle().isEmpty())
    config_key += QLatin1Char('|') + entry->GetTitle();
  // Icons alike in both are told apart by the order they came in.
  const QList<QString> taken = config_keys_.values();
  const QString base = config_key;
  for (int n = 2; taken.contains(config_key); ++n)
    config_key = base + QLatin1Char('#') + QString::number(n);
  config_keys_[service] = config_key;
  int row = InsertRow(config_key);
  beginInsertRows(QModelIndex(), row, row);
  services_.insert(row, service);
  entries_[service] = entry;
  endInsertRows();
  emit hiddenActiveCountChanged();
  emit containedCountChanged();
}

void SystemTrayHandler::OnIconDeleted(const QString& service) {
  int row = IndexOf(service);
  if (row == -1) {
    LOG(WARNING) << absl::StrCat("OnIconDeleted: '", service.toStdString(),
      "' not in list, skipping.");
    return;
  }
  LOG(INFO) << absl::StrCat("OnIconDeleted: '", service.toStdString(), "'.");

  int key = icon_keys_.value(service, -1);

  beginRemoveRows(QModelIndex(), row, row);
  services_.removeAt(row);
  delete entries_.take(service);
  icon_revisions_.remove(service);
  icon_keys_.remove(service);
  config_keys_.remove(service);
  user_hidden_.remove(service);
  endRemoveRows();

  if (key >= 0) {
    QWriteLocker locker(&images_lock_);
    icon_images_.remove(key);
  }
  emit hiddenActiveCountChanged();
  emit containedCountChanged();
}

void SystemTrayHandler::OnEntryIconChanged(const QString& service) {
  int row = IndexOf(service);
  if (row == -1) return;

  TrayIconItem* entry = entries_.value(service, nullptr);
  if (!entry) return;

  int key = icon_keys_.value(service, -1);
  if (key >= 0) {
    QWriteLocker locker(&images_lock_);
    icon_images_[key] = entry->GetImage();
  }

  icon_revisions_[service]++;
  QModelIndex idx = index(row);
  emit dataChanged(idx, idx, { IconRevisionRole });
}

void SystemTrayHandler::OnEntryTooltipChanged(const QString& service) {
  int row = IndexOf(service);
  if (row == -1) return;
  QModelIndex idx = index(row);
  emit dataChanged(idx, idx, { TooltipRole });
}

void SystemTrayHandler::OnEntryStatusChanged(const QString& service) {
  int row = IndexOf(service);
  if (row == -1) return;
  QModelIndex idx = index(row);
  emit dataChanged(idx, idx, { IsVisibleRole, NeedsAttentionRole });
  emit hiddenActiveCountChanged();
  emit containedCountChanged();
}

int SystemTrayHandler::IndexOf(const QString& service) const {
  return services_.indexOf(service);
}

// The StatusNotifierItem id and title name an icon across restarts; the
// D-Bus service, the fallback, does not.
QString SystemTrayHandler::KeyOf(const QString& service) const {
  return config_keys_.value(service, service);
}

// Icons never arranged come first, as new icons do in the original dock;
// the others keep their saved order.
int SystemTrayHandler::InsertRow(const QString& key) const {
  const int rank = order_.indexOf(key);
  for (int row = 0; row < services_.size(); ++row) {
    if (order_.indexOf(KeyOf(services_.at(row))) > rank) return row;
  }
  return services_.size();
}

int SystemTrayHandler::containedCount() const {
  int count = 0;
  for (const QString& service : services_) {
    TrayIconItem* entry = entries_.value(service, nullptr);
    if (entry && entry->IsVisible() && contained_.contains(KeyOf(service)))
      ++count;
  }
  return count;
}

int SystemTrayHandler::rowOf(const QString& service) const {
  return IndexOf(service);
}

void SystemTrayHandler::move(int from, int to) {
  if (from == to || from < 0 || to < 0 || from >= services_.size()
      || to >= services_.size())
    return;
  // beginMoveRows wants the row the item goes before, in the old order.
  if (!beginMoveRows(QModelIndex(), from, from, QModelIndex(),
                     to > from ? to + 1 : to))
    return;
  services_.move(from, to);
  endMoveRows();
}

void SystemTrayHandler::saveOrder() {
  QStringList order;
  for (const QString& service : services_) order.append(KeyOf(service));
  // Icons not shown now keep their place after the others.
  for (const QString& key : std::as_const(order_)) {
    if (!order.contains(key)) order.append(key);
  }
  order_ = order;
  SaveArrangement();
}

void SystemTrayHandler::setContained(const QString& service, bool contained) {
  const int row = IndexOf(service);
  if (row == -1) return;
  const QString key = KeyOf(service);
  if (contained_.contains(key) == contained) return;
  if (contained)
    contained_.insert(key);
  else
    contained_.remove(key);
  SaveArrangement();
  emit dataChanged(index(row), index(row), {ContainedRole});
  emit containedCountChanged();
}

void SystemTrayHandler::setHeld(const QString& service, bool held) {
  const int row = IndexOf(service);
  if (row == -1) return;
  const QString key = KeyOf(service);
  if (held_.contains(key) == held) return;
  if (held)
    held_.insert(key);
  else
    held_.remove(key);
  SaveArrangement();
  emit dataChanged(index(row), index(row), {HeldRole});
}

void SystemTrayHandler::setExpanded(bool expanded) {
  if (expanded_ == expanded) return;
  expanded_ = expanded;
  SaveArrangement();
  emit expandedChanged();
}

// The dock's own file: the panel's tray configuration and the original
// dock's settings stay as they are.
static QString ArrangementPath() {
  return QStandardPaths::writableLocation(
           QStandardPaths::GenericConfigLocation)
         + QStringLiteral("/GXDE/gxde-dock-neo/tray.conf");
}

void SystemTrayHandler::LoadArrangement() {
  QSettings settings(ArrangementPath(), QSettings::IniFormat);
  order_ = settings.value(QStringLiteral("order")).toStringList();
  const QStringList contained =
    settings.value(QStringLiteral("contained")).toStringList();
  contained_ = QSet<QString>(contained.begin(), contained.end());
  const QStringList held = settings.value(QStringLiteral("held")).toStringList();
  held_ = QSet<QString>(held.begin(), held.end());
  expanded_ = settings.value(QStringLiteral("expanded"), true).toBool();
}

void SystemTrayHandler::SaveArrangement() const {
  const QString path = ArrangementPath();
  QDir().mkpath(QFileInfo(path).absolutePath());
  QSettings settings(path, QSettings::IniFormat);
  settings.setValue(QStringLiteral("order"), order_);
  settings.setValue(QStringLiteral("contained"), QStringList(
    contained_.begin(), contained_.end()));
  settings.setValue(QStringLiteral("held"), QStringList(
    held_.begin(), held_.end()));
  settings.setValue(QStringLiteral("expanded"), expanded_);
}

}  // namespace frontend
}  // namespace panel
