// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_TRASH_INFO_H_
#define SRC_DOCK_TRASH_INFO_H_

#include <QFileSystemWatcher>
#include <QObject>
#include <QStringList>
#include <QTimer>

namespace dock {

/**
 * @brief The user's trash, for the fashion mode's trash item: how many
 *        items it holds, and the actions on it.
 *
 * @details Counts the entries of @c $XDG_DATA_HOME/Trash/files, again
 *          whenever that folder changes.
 */
class TrashInfo : public QObject {
  Q_OBJECT
  Q_PROPERTY(int count READ Count NOTIFY CountChanged)

 public:
  explicit TrashInfo(QObject* parent = nullptr);

  int Count() const { return count_; }

  /// Opens the trash in the file manager.
  Q_INVOKABLE void open();
  /// Empties the trash; the file manager asks first.
  Q_INVOKABLE void empty();
  /// Moves the files of @p urls (file:// URLs) to the trash.
  Q_INVOKABLE void moveToTrash(const QStringList& urls);

 signals:
  void CountChanged();

 private:
  void Watch();
  void Recount();

  QString files_path_;
  QFileSystemWatcher watcher_;
  // Changes come in bursts while files are moved: counted once after.
  QTimer recount_timer_;
  int count_ = 0;
};

}  // namespace dock

#endif  // SRC_DOCK_TRASH_INFO_H_
