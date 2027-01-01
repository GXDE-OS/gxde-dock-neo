// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// A menu item with a check mark that follows `selected` instead of toggling
// on click, for picking one of several settings.
DockMenuItem {
  id: root

  property bool selected: false

  checkable: true
  checked: selected
  onToggled: checked = Qt.binding(() => root.selected)
}
