// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/trash_info.h"

#include <QDir>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>

namespace dock {

TrashInfo::TrashInfo(QObject* parent) : QObject(parent) {
  files_path_ = QStandardPaths::writableLocation(
    QStandardPaths::GenericDataLocation) + QStringLiteral("/Trash/files");
  recount_timer_.setSingleShot(true);
  recount_timer_.setInterval(200);
  connect(&recount_timer_, &QTimer::timeout, this, &TrashInfo::Recount);
  connect(&watcher_, &QFileSystemWatcher::directoryChanged, this,
    [this] { recount_timer_.start(); });
  Watch();
  Recount();
}

void TrashInfo::Watch() {
  // The folder may not exist until something is first trashed: it is
  // made, empty, so that it can be watched.
  QDir().mkpath(files_path_);
  if (!watcher_.directories().contains(files_path_))
    watcher_.addPath(files_path_);
}

void TrashInfo::Recount() {
  Watch();
  const int count = QDir(files_path_).entryList(
    QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot)
    .size();
  if (count == count_) return;
  count_ = count;
  emit CountChanged();
}

void TrashInfo::open() {
  QProcess::startDetached(QStringLiteral("gio"),
    {QStringLiteral("open"), QStringLiteral("trash:///")});
}

void TrashInfo::empty() {
  QProcess::startDetached(QStringLiteral("gxde-file-manager"),
    {QStringLiteral("--clear-trash")});
}

void TrashInfo::moveToTrash(const QStringList& urls) {
  QStringList arguments{QStringLiteral("trash"), QStringLiteral("-f")};
  for (const QString& url : urls) {
    const QUrl parsed(url);
    if (parsed.isLocalFile()) arguments.append(parsed.toLocalFile());
  }
  if (arguments.size() > 2)
    QProcess::startDetached(QStringLiteral("gio"), arguments);
}

}  // namespace dock
