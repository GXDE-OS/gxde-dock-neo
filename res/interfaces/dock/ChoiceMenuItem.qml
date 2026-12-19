// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// A menu item with a check mark that follows `selected` instead of toggling
// on click, for picking one of several settings.
Gx.MenuItem {
  id: root

  property bool selected: false

  checkable: true
  checked: selected
  onToggled: checked = Qt.binding(() => root.selected)
}
