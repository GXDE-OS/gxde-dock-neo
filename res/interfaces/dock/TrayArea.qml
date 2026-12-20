// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// The StatusNotifierItem icons of the efficient mode, each in a cell of its
// own, behind the container that holds the icons put away.
//
// An icon is dragged along the row to reorder it. Dropped off the dock it
// goes into the container, whose popup opens as the drag starts to show
// where; dragged from that popup back onto the dock it comes out again.
//
// The drags go through the system's drag and drop, as in the original
// dock: the compositor carries them over the dock, the popup and the rest
// of the screen alike, where a drag of our own would depend on which of
// our surfaces the compositor gives the pointer to. The dock's DropArea
// reports the drag's moves and its drop here.
Row {
  id: root

  required property DockMetrics metrics

  // The dragged icon is over the dock: it takes a place in the row.
  property bool dragOver: false
  // The drop landed on the dock.
  property bool droppedOnDock: false

  height: metrics.itemHeight

  // The model row of the icon in the dock under the global x, or -1.
  function rowAt(globalX) {
    for (let i = 0; i < icons.count; ++i) {
      const icon = icons.itemAt(i)
      if (!icon || icon.width <= 0 || icon.dragged)
        continue
      const left = icon.mapToGlobal(0, 0).x
      if (globalX >= left && globalX < left + icon.width)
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
    const row = rowAt(pos.x)
    const from = TrayHandler.rowOf(metrics.trayDragged) // qmllint disable unqualified
    if (row >= 0 && from >= 0 && row !== from)
      TrayHandler.move(from, row) // qmllint disable unqualified
  }

  // Dropped on the dock, the icon comes out of the container; dropped on
  // the container's arrow, it stays where it was.
  function dropped(pos) {
    droppedOnDock = true
    const corner = container.mapToGlobal(0, 0)
    const onContainer = pos.x >= corner.x && pos.x < corner.x + container.width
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
      shown: is_visible && (dragged ? root.dragOver : !contained)
      systemDrag: true
      onDragStarted: root.startDrag(icon)
      onSystemDragFinished: root.endDrag()
    }
  }
}
