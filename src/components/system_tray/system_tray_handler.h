/*
 * system_tray_handler.h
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

#ifndef SRC_COMPONENTS_SYSTEM_TRAY_SYSTEM_TRAY_HANDLER_H_
#define SRC_COMPONENTS_SYSTEM_TRAY_SYSTEM_TRAY_HANDLER_H_

#include <QAbstractListModel>
#include <QHash>
#include <QImage>
#include <QList>
#include <QReadWriteLock>
#include <QSet>
#include <QString>
#include <QStringList>

#include "src/info_server/tray_handler/tray_handler.h"
#include "src/components/system_tray/tray_icon_item.h"

namespace panel {
namespace frontend {

// QAbstractListModel that exposes the set of StatusNotifierItem icons to QML.
// Thread-safe icon image access for the rendering thread is handled via
// GetIconImage() which is protected by a QReadWriteLock.
class SystemTrayHandler : public QAbstractListModel {
  Q_OBJECT

 public:
  enum Roles {
    ServiceRole       = Qt::UserRole + 1,
    RealServiceRole,
    TitleRole,
    AppIdRole,
    TooltipRole,
    IsVisibleRole,
    IsConfigVisibleRole,
    NeedsAttentionRole,
    IconRevisionRole,
    IconKeyRole,
    // The dock's own arrangement of the icons, kept apart from the panel's
    // configuration: a name that outlives the D-Bus connection, whether
    // the icon is hidden away in the efficient mode's container, and
    // whether it stays out when the fashion mode's tray is folded.
    KeyRole,
    ContainedRole,
    HeldRole,
  };

  Q_PROPERTY(int hiddenActiveCount READ hiddenActiveCount
    NOTIFY hiddenActiveCountChanged)
  Q_PROPERTY(bool expandIconOnLeft READ expandIconOnLeft
    WRITE setExpandIconOnLeft NOTIFY expandIconOnLeftChanged)

  // The fashion mode's tray shows all its icons, or only the held ones.
  Q_PROPERTY(bool expanded READ expanded WRITE setExpanded
    NOTIFY expandedChanged)
  // Shown icons hidden away in the efficient mode's container.
  Q_PROPERTY(int containedCount READ containedCount
    NOTIFY containedCountChanged)

  explicit SystemTrayHandler(QObject* parent = nullptr);
  ~SystemTrayHandler() = default;

  int rowCount(const QModelIndex& parent = QModelIndex()) const override;
  QVariant data(const QModelIndex& index,
    int role = Qt::DisplayRole) const override;
  QHash<int, QByteArray> roleNames() const override;

  int hiddenActiveCount() const;
  bool expandIconOnLeft() const { return expand_icon_on_left_; }
  bool expanded() const { return expanded_; }
  int containedCount() const;

  // Called by TrayIconImageProvider from the render thread.
  QImage GetIconImage(int key) const;

  /* ---------- For backend usage ---------- */
  void Activate(const QString& service, int x, int y);
  bool ContextMenu(const QString& service, int x, int y);
  void SecondaryActivate(const QString& service, int x, int y);
  void Scroll(const QString& service, int delta);

  /* ---------- For QML usage ---------- */
  Q_INVOKABLE void activate(const QString& service, int x, int y);
  // True when the item's menu is being fetched; menuFetched follows.
  Q_INVOKABLE bool contextMenu(const QString& service, int x, int y);
  Q_INVOKABLE void menuEvent(const QString& service, int id,
    const QString& event);
  Q_INVOKABLE void secondaryActivate(const QString& service, int x, int y);
  Q_INVOKABLE void scroll(const QString& service, int delta);
  Q_INVOKABLE void setConfigVisible(const QString& service, bool visible);
  Q_INVOKABLE void setExpandIconOnLeft(bool value);

  // Rearranging the icons by drag. The order is saved once the drag ends.
  Q_INVOKABLE int rowOf(const QString& service) const;
  Q_INVOKABLE void move(int from, int to);
  Q_INVOKABLE void saveOrder();
  Q_INVOKABLE void setContained(const QString& service, bool contained);
  Q_INVOKABLE void setHeld(const QString& service, bool held);
  void setExpanded(bool expanded);

signals:
  void hiddenActiveCountChanged();
  void expandIconOnLeftChanged();
  void expandedChanged();
  void containedCountChanged();
  void menuFetched(const QString& service, const QVariantList& items);

 private:
  int IndexOf(const QString& service) const;
  QString KeyOf(const QString& service) const;
  // Where a new icon goes: after the icons saved before it.
  int InsertRow(const QString& key) const;
  void LoadArrangement();
  void SaveArrangement() const;

  QList<QString> services_;
  QHash<QString, TrayIconItem*> entries_;
  QHash<QString, int> icon_revisions_;
  QHash<QString, int> icon_keys_;
  // KeyOf() of each service, fixed when the icon appears.
  QHash<QString, QString> config_keys_;
  int next_key_ = 0;

  // Thread-safe image cache: written on main thread, read on render thread.
  mutable QReadWriteLock images_lock_;
  QHash<int, QImage> icon_images_;

  // User-controlled hide set (service → hidden), persisted via TrayConfigHandler.
  QHash<QString, bool> user_hidden_;
  bool expand_icon_on_left_ = false;

  // The dock's arrangement, by KeyOf(): saved order, contained and held.
  QStringList order_;
  QSet<QString> contained_;
  QSet<QString> held_;
  bool expanded_ = true;

  backend::TrayHandler* tray_handler_ = nullptr;

 private slots:
  void OnIconAdded(const QString& service);
  void OnIconDeleted(const QString& service);
  void OnEntryIconChanged(const QString& service);
  void OnEntryTooltipChanged(const QString& service);
  void OnEntryStatusChanged(const QString& service);
};

}  // namespace frontend
}  // namespace panel

#endif  // SRC_COMPONENTS_SYSTEM_TRAY_SYSTEM_TRAY_HANDLER_H_
