/*
 * tray_menu.cc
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

#include "src/components/system_tray/tray_menu.h"

#include <QDateTime>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>

namespace panel {
namespace frontend {

namespace {

constexpr char kInterface[] = "com.canonical.dbusmenu";

// Labels mark their access key with an underscore and write a literal one
// twice. The dock shows no access keys.
QString PlainLabel(const QString& label) {
  QString result;
  result.reserve(label.size());
  for (qsizetype i = 0; i < label.size(); ++i) {
    if (label[i] == QLatin1Char('_')) {
      if (i + 1 < label.size() && label[i + 1] == QLatin1Char('_')) {
        result.append(QLatin1Char('_'));
        ++i;
      }
      continue;
    }
    result.append(label[i]);
  }
  return result;
}

}  // namespace

TrayMenu::TrayMenu(const QString& service, const QString& path,
    QObject* parent)
    : QObject(parent), service_(service), path_(path) {}

void TrayMenu::Fetch() {
  QDBusMessage call = QDBusMessage::createMethodCall(service_, path_,
    QLatin1String(kInterface), QStringLiteral("AboutToShow"));
  call << 0;
  auto* watcher = new QDBusPendingCallWatcher(
    QDBusConnection::sessionBus().asyncCall(call), this);
  // Not every app answers AboutToShow; read the menu either way.
  connect(watcher, &QDBusPendingCallWatcher::finished, this,
      [this](QDBusPendingCallWatcher* w) {
    w->deleteLater();
    GetLayout();
  });
}

void TrayMenu::GetLayout() {
  QDBusMessage call = QDBusMessage::createMethodCall(service_, path_,
    QLatin1String(kInterface), QStringLiteral("GetLayout"));
  call << 0 << -1 << QStringList();
  auto* watcher = new QDBusPendingCallWatcher(
    QDBusConnection::sessionBus().asyncCall(call), this);
  connect(watcher, &QDBusPendingCallWatcher::finished, this,
      [this](QDBusPendingCallWatcher* w) {
    w->deleteLater();
    const QDBusMessage reply = w->reply();
    if (reply.type() != QDBusMessage::ReplyMessage
        || reply.arguments().size() < 2) {
      emit Fetched({});
      return;
    }
    const QVariantMap root =
      ReadItem(reply.arguments().at(1).value<QDBusArgument>());
    emit Fetched(root.value(QStringLiteral("children")).toList());
  });
}

void TrayMenu::SendEvent(int id, const QString& event) {
  QDBusMessage call = QDBusMessage::createMethodCall(service_, path_,
    QLatin1String(kInterface), QStringLiteral("Event"));
  call << id << event << QVariant::fromValue(QDBusVariant(QString()))
       << static_cast<uint>(QDateTime::currentSecsSinceEpoch());
  QDBusConnection::sessionBus().asyncCall(call);
}

QVariantMap TrayMenu::ReadItem(const QDBusArgument& arg) {
  int id = 0;
  QVariantMap properties;
  QVariantList children;

  arg.beginStructure();
  arg >> id >> properties;
  arg.beginArray();
  while (!arg.atEnd()) {
    QDBusVariant child;
    arg >> child;
    const QVariantMap item =
      ReadItem(child.variant().value<QDBusArgument>());
    if (item.value(QStringLiteral("visible")).toBool()) {
      children.append(item);
    }
  }
  arg.endArray();
  arg.endStructure();

  QVariantMap item;
  item.insert(QStringLiteral("id"), id);
  item.insert(QStringLiteral("separator"),
    properties.value(QStringLiteral("type")).toString()
      == QLatin1String("separator"));
  item.insert(QStringLiteral("label"),
    PlainLabel(properties.value(QStringLiteral("label")).toString()));
  item.insert(QStringLiteral("enabled"),
    properties.value(QStringLiteral("enabled"), true).toBool());
  item.insert(QStringLiteral("visible"),
    properties.value(QStringLiteral("visible"), true).toBool());
  item.insert(QStringLiteral("toggle"),
    properties.value(QStringLiteral("toggle-type")).toString());
  item.insert(QStringLiteral("checked"),
    properties.value(QStringLiteral("toggle-state")).toInt() == 1);
  item.insert(QStringLiteral("icon_name"),
    properties.value(QStringLiteral("icon-name")).toString());
  const QByteArray icon_data =
    properties.value(QStringLiteral("icon-data")).toByteArray();
  item.insert(QStringLiteral("icon_data"), icon_data.isEmpty() ? QString()
    : QStringLiteral("data:image/png;base64,")
      + QString::fromLatin1(icon_data.toBase64()));
  item.insert(QStringLiteral("children"), children);
  return item;
}

}  // namespace frontend
}  // namespace panel
