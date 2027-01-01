// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_PLUGIN_PATHS_H_
#define SRC_DOCK_PLUGIN_PATHS_H_

#include <memory>

class QTemporaryDir;

namespace dock {

// Qt loads every installed plugin of a kind it needs, all the image formats
// to read one picture, whatever the app asks for. GXDE installs DTK's next
// to Qt's own. This points Qt at a copy of its plugin folders, made of links,
// that leaves DTK's out. Call it before the application object is made, and
// keep the returned folder for as long as the app runs.
std::unique_ptr<QTemporaryDir> UsePluginsWithoutDtk();

}  // namespace dock

#endif  // SRC_DOCK_PLUGIN_PATHS_H_
