// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/plugin_paths.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSet>
#include <QStandardPaths>
#include <QTemporaryDir>

#include "absl/log/log.h"
#include "absl/strings/str_cat.h"

namespace dock {

namespace {

// The kinds of plugin a Qt GUI app loads on its own. Plugins of other kinds
// are loaded only when asked for by name, and keep their folders whole.
const QSet<QString>& ScannedKinds() {
  static const QSet<QString> kinds = {
    QStringLiteral("platforms"),
    QStringLiteral("platformthemes"),
    QStringLiteral("platforminputcontexts"),
    QStringLiteral("styles"),
    QStringLiteral("imageformats"),
    QStringLiteral("iconengines"),
  };
  return kinds;
}

// A DTK plugin needs a DTK library, or, as DTK's X11 platform does, carries
// DTK's code in itself.
bool IsDtkPlugin(const QString& path) {
  QFile file(path);
  if (!file.open(QIODevice::ReadOnly)) {
    return false;
  }
  const QByteArray data = file.readAll();
  return data.contains("libdtk") || data.contains("deepin_platform_plugin");
}

}  // namespace

std::unique_ptr<QTemporaryDir> UsePluginsWithoutDtk() {
  QString runtime =
    QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
  if (runtime.isEmpty()) {
    runtime = QDir::tempPath();
  }
  auto copy = std::make_unique<QTemporaryDir>(
    runtime + QStringLiteral("/gxde-dock-plugins-XXXXXX"));
  if (!copy->isValid()) {
    LOG(WARNING) << "Could not make a plugin folder without DTK.";
    return nullptr;
  }
  const QDir root(copy->path());

  int left_out = 0;
  // The first folder that has a plugin wins, as it does for Qt.
  for (const QString& path : QCoreApplication::libraryPaths()) {
    const QDir dir(path);
    const QFileInfoList kinds =
      dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QFileInfo& kind : kinds) {
      const QString name = kind.fileName();
      if (!ScannedKinds().contains(name)) {
        if (!root.exists(name)) {
          QFile::link(kind.absoluteFilePath(), root.filePath(name));
        }
        continue;
      }
      root.mkpath(name);
      const QDir target(root.filePath(name));
      const QFileInfoList entries = QDir(kind.absoluteFilePath())
        .entryInfoList(QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot);
      for (const QFileInfo& entry : entries) {
        if (target.exists(entry.fileName())) {
          continue;
        }
        if (entry.isFile() && IsDtkPlugin(entry.absoluteFilePath())) {
          ++left_out;
          continue;
        }
        QFile::link(entry.absoluteFilePath(),
          target.filePath(entry.fileName()));
      }
    }
  }

  QCoreApplication::setLibraryPaths({copy->path()});
  LOG(INFO) << absl::StrCat("Left ", left_out, " DTK plugins out.");
  return copy;
}

}  // namespace dock
