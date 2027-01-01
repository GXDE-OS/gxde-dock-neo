/*
 * tray_menu.h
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

#ifndef SRC_COMPONENTS_SYSTEM_TRAY_TRAY_MENU_H_
#define SRC_COMPONENTS_SYSTEM_TRAY_TRAY_MENU_H_

#include <QObject>
#include <QString>
#include <QVariantList>

class QDBusArgument;

namespace panel {
namespace frontend {

// Reads a tray item's menu over com.canonical.dbusmenu and sends the user's
// choices back. The dock draws the menu itself, from the items this gives.
class TrayMenu : public QObject {
  Q_OBJECT

 public:
  TrayMenu(const QString& service, const QString& path,
    QObject* parent = nullptr);

  // Lets the app prepare the menu, then reads all of it. Emits Fetched.
  void Fetch();
  // Tells the app about an item: "clicked", "opened" or "closed".
  void SendEvent(int id, const QString& event);

 signals:
  // Each item is a map: id, separator, label, enabled, visible, toggle
  // ("checkmark", "radio" or empty), checked, icon_name, icon_data (a data
  // URL), and children, a list of such maps when it opens a submenu.
  void Fetched(const QVariantList& items);

 private:
  void GetLayout();
  static QVariantMap ReadItem(const QDBusArgument& arg);

  QString service_;
  QString path_;
};

}  // namespace frontend
}  // namespace panel

#endif  // SRC_COMPONENTS_SYSTEM_TRAY_TRAY_MENU_H_
