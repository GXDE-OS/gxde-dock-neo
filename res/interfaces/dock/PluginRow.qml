// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// Plugins in a line whose order the user sets by dragging them. Each sits
// where `order` puts it, so a move never reparents the item being dragged,
// which would end its drag. The row takes in its children that have a sort
// plugin, and those of the areas in `areas`.
Item {
  id: root

  property bool vertical: false
  // The mode whose places the row keeps, as the original numbers it:
  // 0 fashion, 1 efficient.
  property int mode: 0
  // The place of the first plugin. The original counts the fashion tray
  // first.
  property int firstPlace: 1
  property list<Item> areas
  readonly property bool holdsCells: true
  property var order: []

  readonly property var places: {
    const starts = []
    let along = 0
    let across = 0
    for (const item of order) {
      starts.push(along)
      if (item.visible && item.width > 0 && item.height > 0) {
        along += vertical ? item.height : item.width
        across = Math.max(across, vertical ? item.width : item.height)
      }
    }
    return { starts: starts, length: along, thickness: across }
  }

  implicitWidth: vertical ? places.thickness : places.length
  implicitHeight: vertical ? places.length : places.thickness
  width: implicitWidth
  height: implicitHeight

  function startOf(item) {
    const index = order.indexOf(item)
    return index < 0 ? 0 : places.starts[index]
  }

  function sortable(item) {
    return typeof item.sortPlugin === "string" && item.sortPlugin !== ""
  }

  // The item's key in its plugin's settings; none for one that has nothing
  // to name it by yet.
  function keyOf(item) {
    return item.sortName !== "" ? item.sortName + "_" + mode : ""
  }

  // qmllint disable unqualified

  // The order the settings give: by place, the ones placed -1 last, the
  // rest as they are.
  function sort() {
    const ranked = order.map((item, index) => {
      const key = keyOf(item)
      const fallback = item.sortDefaults[mode]
      return {
        item: item,
        index: index,
        place: key !== "" ? Number(PluginSettings.value(item.sortPlugin, key, fallback))
                          : fallback
      }
    })
    ranked.sort((a, b) => {
      if ((a.place === -1) !== (b.place === -1))
        return a.place === -1 ? 1 : -1
      return a.place - b.place || a.index - b.index
    })
    order = ranked.map((entry) => entry.item)
  }

  // As the original saves an order: the plugins shown numbered in turn.
  // Hidden ones keep their places; some share a key with one shown, as the
  // two looks of the notifications do.
  function save() {
    let place = firstPlace
    for (const item of order) {
      if (!item.visible)
        continue
      const key = keyOf(item)
      if (key !== "")
        PluginSettings.setValue(item.sortPlugin, key, place)
      ++place
    }
  }

  // qmllint enable unqualified

  Component.onCompleted: {
    for (const area of areas) {
      for (const child of Array.from(area.children)) {
        if (sortable(child))
          child.parent = root
      }
    }
    const items = Array.from(children).filter(sortable)
    for (const item of items) {
      // Along the line by the order, centred across it.
      item.x = Qt.binding(() => root.vertical
        ? Math.round((root.width - item.width) / 2)
        : root.startOf(item))
      item.y = Qt.binding(() => root.vertical
        ? root.startOf(item)
        : Math.round((root.height - item.height) / 2))
    }
    order = items
    sort()
  }
}
