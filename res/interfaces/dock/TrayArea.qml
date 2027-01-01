// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The StatusNotifierItem icons of the efficient mode, each in a cell of its
// own, behind the container that holds the icons put away.
//
// An icon is dragged along the dock to reorder it. Dropped off the dock it
// goes into the container, whose popup opens as the drag starts to show
// where; dragged from that popup back onto the dock it comes out again.
//
// The drags go through the system's drag and drop, as in the original
// dock: the compositor carries them over the dock, the popup and the rest
// of the screen alike, where a drag of our own would depend on which of
// our surfaces the compositor gives the pointer to. The dock's DropArea
// reports the drag's moves and its drop here.
DockLine {
  id: root

  required property DockMetrics metrics

  // The dragged icon is over the dock: it takes a place in the row.
  property bool dragOver: false
  // The drop landed on the dock.
  property bool droppedOnDock: false

  vertical: metrics.vertical

  // The model row of the icon in the dock under the global position, or
  // -1: going by the place along the dock.
  function rowAt(pos) {
    const along = metrics.along(pos)
    for (let i = 0; i < icons.count; ++i) {
      const icon = icons.itemAt(i)
      if (!icon || icon.width <= 0 || icon.dragged)
        continue
      const start = metrics.along(icon.mapToGlobal(0, 0))
      if (along >= start && along < start + (metrics.vertical ? icon.height : icon.width))
        return icon.index
    }
    return -1
  }

  function startDrag(icon) {
    metrics.trayDragged = icon.service
    // An icon of the dock starts on the dock, one of the popup off it.
    dragOver = !icon.contained
    droppedOnDock = false
    container.dropping = true
  }

  // The drag moves over the dock: the icon's place follows the pointer.
  function dragMoved(pos) {
    dragOver = true
    const row = rowAt(pos)
    const from = TrayHandler.rowOf(metrics.trayDragged) // qmllint disable unqualified
    if (row >= 0 && from >= 0 && row !== from)
      TrayHandler.move(from, row) // qmllint disable unqualified
  }

  // Dropped on the dock, the icon comes out of the container; dropped on
  // the container's arrow, it stays where it was.
  function dropped(pos) {
    droppedOnDock = true
    const start = metrics.along(container.mapToGlobal(0, 0))
    const along = metrics.along(pos)
    const onContainer = along >= start
                        && along < start + (metrics.vertical ? container.height : container.width)
    if (!onContainer)
      TrayHandler.setContained(metrics.trayDragged, false) // qmllint disable unqualified
  }

  // Dropped anywhere off the dock, the icon goes into the container.
  function endDrag() {
    if (!droppedOnDock)
      TrayHandler.setContained(metrics.trayDragged, true) // qmllint disable unqualified
    TrayHandler.saveOrder() // qmllint disable unqualified
    dragOver = false
    container.dropping = false
    metrics.trayDragged = ""
  }

  ContainerItem {
    id: container
    metrics: root.metrics
    onDragStarted: (icon) => root.startDrag(icon)
    onSystemDragFinished: root.endDrag()
  }

  Repeater {
    id: icons
    model: TrayHandler // qmllint disable unqualified

    delegate: TrayIcon {
      id: icon
      metrics: root.metrics
      // A cell of the efficient mode: as tall as the dock and as wide as a
      // tray cell, or beside a side dock the other way round.
      cellWidth: root.metrics.vertical ? root.metrics.thickness : root.metrics.trayCellSize
      cellHeight: root.metrics.vertical ? root.metrics.trayCellSize : root.metrics.itemHeight
      shown: is_visible && (dragged ? root.dragOver : !contained)
      systemDrag: true
      onDragStarted: root.startDrag(icon)
      onSystemDragFinished: root.endDrag()
    }
  }
}
