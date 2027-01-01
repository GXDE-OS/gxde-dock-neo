// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// A tray item's menu, built from the items TrayHandler reads from its app.
DockMenu {
  id: root

  property string service
  // The submenus made for the current items, to drop with them.
  property var submenus: []

  function load(items) {
    while (count > 0) {
      const item = takeItem(0)
      if (item)
        item.destroy()
    }
    for (const menu of submenus)
      menu.destroy()
    submenus = []
    fill(root, items)
  }

  function fill(menu, items) {
    for (const entry of items) {
      if (entry.separator) {
        menu.addItem(separatorComponent.createObject(menu.contentItem))
      } else if (entry.children.length > 0) {
        const submenu = submenuComponent.createObject(root, { title: entry.label })
        fill(submenu, entry.children)
        submenus.push(submenu)
        menu.addMenu(submenu)
      } else {
        const item = itemComponent.createObject(menu.contentItem, {
          text: entry.label,
          enabled: entry.enabled,
          checkable: entry.toggle !== "",
          checked: entry.checked,
          entryId: entry.id
        })
        item.icon.name = entry.icon_name
        item.icon.source = entry.icon_data
        menu.addItem(item)
      }
    }
  }

  onAboutToShow: TrayHandler.menuEvent(service, 0, "opened") // qmllint disable unqualified
  onClosed: TrayHandler.menuEvent(service, 0, "closed") // qmllint disable unqualified

  Component {
    id: itemComponent

    DockMenuItem {
      property int entryId
      onTriggered: TrayHandler.menuEvent(root.service, entryId, "clicked") // qmllint disable unqualified
    }
  }

  Component {
    id: separatorComponent
    DockMenuSeparator { }
  }

  Component {
    id: submenuComponent
    DockMenu { }
  }
}
