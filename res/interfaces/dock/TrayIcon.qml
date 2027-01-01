// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// One StatusNotifierItem icon, a delegate of TrayHandler: a 16px picture
// that blinks while the app asks for attention, its clicks forwarded to the
// app. Pressed and moved, the icon is dragged: the dock decides what a move
// and a drop do, from the global pointer positions the signals carry.
Item {
  id: root

  required property DockMetrics metrics
  required property int index
  required property string service
  required property string tooltip
  required property bool is_visible
  required property bool needs_attention
  required property bool contained
  required property bool held
  required property int icon_revision
  required property int icon_key

  // Whether the icon takes its place in the row. An icon left out keeps
  // a width of 0 rather than going invisible, so that a drag it carries
  // goes on when the icon changes rows.
  property bool shown: is_visible
  property int cellWidth: metrics.trayCellSize
  property int cellHeight: metrics.itemHeight
  // Fashion mode puts every icon on a rounded plate.
  property bool plate: false
  property bool tipEnabled: true
  property bool draggable: true
  // Drag through the system's drag and drop, to another window. An icon
  // in a popup needs it: the compositor stops sending the popup the
  // pointer once it leaves, button held or not, where the dock keeps it.
  property bool systemDrag: false
  // How far the pointer moves with the button held before a drag starts.
  property int dragDistance: metrics.dragThreshold

  readonly property bool dragged: metrics.trayDragged === service
  readonly property string source: icon_key >= 0
    ? "image://trayicon/" + icon_key + "/" + icon_revision : ""

  signal dragStarted(point pos)
  signal dragMoved(point pos)
  signal dragEnded(point pos)
  // The end of a system drag, wherever it was dropped.
  signal systemDragFinished()
  // The icon was clicked, with any button; by the right one, once the menu
  // it opened is gone.
  signal used()

  width: shown ? cellWidth : 0
  height: cellHeight

  // Set while the app's menu is read, to show it once it arrives.
  property bool menuPending: false
  property point menuPos

  Connections {
    target: root.menuPending ? TrayHandler : null // qmllint disable unqualified
    function onMenuFetched(service, items) {
      if (service !== root.service)
        return
      root.menuPending = false
      if (items.length === 0) {
        root.used()
        return
      }
      menu.load(items)
      menu.openAt(area, root.menuPos.x, root.menuPos.y)
    }
  }

  TrayMenu {
    id: menu
    service: root.service
    onOpened: root.metrics.menuOpen = true
    onClosed: {
      root.metrics.menuOpen = false
      root.used()
    }
  }

  // The dragged icon leaves an empty place behind.
  readonly property bool painted: shown && !dragged

  // Hover square of the efficient mode.
  Rectangle {
    visible: root.painted && !root.plate && area.containsMouse
    anchors.centerIn: parent
    width: root.metrics.trayCellSize
    height: width
    radius: 6
    color: root.metrics.pluginHoverFill
  }

  // Plate of the fashion mode: dark grey, lighter under the pointer,
  // darker while pressed.
  Rectangle {
    readonly property real grey: (area.pressed ? 20 : area.containsMouse ? 60 : 40) / 255

    visible: root.painted && root.plate
    anchors.fill: parent
    radius: 10
    color: Qt.rgba(grey, grey, grey, 0.5)
  }

  Image {
    visible: root.painted
    anchors.centerIn: parent
    width: root.metrics.trayIconSize
    height: width
    sourceSize: Qt.size(width * Screen.devicePixelRatio,
                        height * Screen.devicePixelRatio)
    source: root.source
    cache: false
    smooth: true
    opacity: root.needs_attention ? blink : 1

    property real blink: 1
    SequentialAnimation on blink {
      running: root.needs_attention && root.painted
      loops: Animation.Infinite
      NumberAnimation { to: 0.3; duration: 600 }
      NumberAnimation { to: 1; duration: 600 }
    }
  }

  DockItemArea {
    id: area

    property point pressPos
    property bool dragging: false

    anchors.fill: parent
    metrics: root.metrics
    tipText: root.tooltip
    tipEnabled: root.tipEnabled

    function globalPoint() {
      return mapToGlobal(mouseX, mouseY)
    }
    onLeftClicked: {
      const p = globalPoint()
      TrayHandler.activate(root.service, p.x, p.y) // qmllint disable unqualified
      root.used()
    }
    onMiddleClicked: {
      const p = globalPoint()
      TrayHandler.secondaryActivate(root.service, p.x, p.y) // qmllint disable unqualified
      root.used()
    }
    onRightClicked: {
      const p = globalPoint()
      root.menuPos = Qt.point(mouseX, mouseY)
      root.menuPending = TrayHandler.contextMenu(root.service, p.x, p.y) // qmllint disable unqualified
      if (!root.menuPending)
        root.used()
    }
    onWheel: (wheel) => TrayHandler.scroll(root.service, wheel.angleDelta.y) // qmllint disable unqualified

    onPressed: (mouse) => {
      pressPos = Qt.point(mouse.x, mouse.y)
    }
    onPositionChanged: (mouse) => {
      const global = mapToGlobal(mouse.x, mouse.y)
      if (dragging) {
        root.dragMoved(global)
        return
      }
      if (!root.draggable || !(pressedButtons & Qt.LeftButton))
        return
      const distance = Math.abs(mouse.x - pressPos.x)
                       + Math.abs(mouse.y - pressPos.y)
      if (root.systemDrag) {
        if (distance > root.dragDistance) {
          suppressClick = true
          root.dragStarted(global)
          dragSource.Drag.active = true
        }
        return
      }
      if (distance > root.dragDistance) {
        dragging = true
        suppressClick = true
        root.dragStarted(global)
      }
    }
    onReleased: (mouse) => {
      if (!dragging)
        return
      dragging = false
      root.dragEnded(mapToGlobal(mouse.x, mouse.y))
    }
    onCanceled: {
      if (!dragging)
        return
      dragging = false
      root.dragEnded(mapToGlobal(mouseX, mouseY))
    }
  }

  // What a system drag carries: the service, and the picture to show.
  Item {
    id: dragSource
    anchors.fill: parent
    Drag.dragType: Drag.Automatic
    Drag.supportedActions: Qt.MoveAction
    Drag.mimeData: ({ "application/x-gxde-dock-tray": root.service })
    Drag.imageSource: root.source
    Drag.imageSourceSize: Qt.size(root.metrics.trayIconSize, root.metrics.trayIconSize)
    Drag.hotSpot: Qt.point(root.metrics.trayIconSize / 2, root.metrics.trayIconSize / 2)
    Drag.onDragFinished: root.systemDragFinished()
  }
}
