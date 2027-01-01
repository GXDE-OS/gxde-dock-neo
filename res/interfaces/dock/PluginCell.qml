// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// One system item of the tray. In efficient mode a 16px status icon in a
// 26px cell, optionally followed by a short text such as the battery level;
// in the fashion tray the icon alone on a rounded plate, like the app
// icons beside it, and draggable to hold it.
Item {
  id: root

  required property DockMetrics metrics
  property string iconName
  property string label
  // Size of the theme icon inside the 16px icon box.
  property int iconSize: metrics.trayIconSize
  // Replaces the theme icon with a drawn one.
  property Component glyph: null
  property alias tipText: area.tipText
  property alias tipEnabled: area.tipEnabled
  // The fashion tray's look, in a cell of this size.
  property bool plate: false
  property int cellSize: metrics.fashionTrayCell
  // The original plugin's name and item key, which its settings go by.
  property string pluginName
  property string itemKey
  // Its place in a row the user orders, as PluginItem keeps it. Plates have
  // drags of their own.
  property string sortPlugin: ""
  property string sortName: ""
  property var sortDefaults: [1, 1]
  // Whether the item can be dragged; only plates are.
  readonly property bool draggable: plate
  // Set while the item is dragged: its place stays empty.
  property bool dragged: false
  // Whether the item is drawn: not while dragged, nor left out at no width.
  readonly property bool painted: width > 0 && !dragged

  // Whether wheel turns over the item are reported, rather than passed on.
  property bool wheelEnabled: false
  readonly property alias area: area
  // What a dragged item shows under the pointer.
  readonly property string dragSource: "image://icon/"
    + (iconName === "" ? "bluetooth-active-symbolic|bluetooth-symbolic" : iconName)

  signal clicked()
  signal rightClicked()
  // One wheel notch: +1 up, -1 down.
  signal wheelStep(int step)
  // Global positions of a drag of the item.
  signal dragStarted(point pos)
  signal dragMoved(point pos)
  signal dragEnded(point pos)

  // Beside a side dock the cell is as wide as the dock, and its text is
  // left out: there is no room for it.
  readonly property bool labelled: !plate && label !== "" && !metrics.vertical
  // A labelled item is at least as wide as the original battery item.
  implicitWidth: metrics.vertical ? metrics.thickness
    : plate ? cellSize
    : !labelled ? metrics.trayCellSize
    : Math.max(60, metrics.trayCellSize + Math.ceil(labelText.implicitWidth) + 8)
  implicitHeight: !metrics.vertical ? metrics.itemHeight
    : plate ? cellSize : metrics.trayCellSize

  // The box the icon is centred in, across the item: the start of a
  // labelled one, else all of it.
  readonly property int iconBox: labelled ? metrics.trayCellSize : width

  Rectangle {
    visible: !root.plate && area.containsMouse
    anchors.centerIn: parent
    width: root.metrics.vertical ? root.metrics.trayCellSize : parent.width
    height: root.metrics.trayCellSize
    radius: 6
    color: root.metrics.pluginHoverFill
  }

  // Plate of the fashion mode, as the app icons have.
  Rectangle {
    readonly property real grey: (area.pressed ? 20 : area.containsMouse ? 60 : 40) / 255

    visible: root.plate && root.painted
    anchors.centerIn: parent
    width: root.cellSize
    height: root.cellSize
    radius: 10
    color: Qt.rgba(grey, grey, grey, 0.5)
  }

  Image {
    id: icon
    x: Math.round((root.iconBox - width) / 2)
    y: Math.round((root.height - height) / 2)
    visible: root.glyph === null && root.painted
    width: root.iconSize
    height: width
    sourceSize: Qt.size(width * Screen.devicePixelRatio,
                        height * Screen.devicePixelRatio)
    source: root.iconName === "" ? "" : "image://icon/" + root.iconName
    smooth: true
  }

  Loader {
    visible: root.painted
    x: Math.round((root.iconBox - width) / 2)
    y: Math.round((root.height - height) / 2)
    sourceComponent: root.glyph
  }

  Text {
    id: labelText
    visible: root.labelled
    x: root.metrics.trayCellSize - 2
    anchors.verticalCenter: parent.verticalCenter
    text: root.label
    color: root.metrics.text
  }

  DockItemArea {
    id: area

    property int accumulated: 0
    property point pressPos
    property bool dragging: false

    anchors.fill: parent
    metrics: root.metrics
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    dragItem: !root.plate && root.sortPlugin !== "" ? root : null
    onLeftClicked: root.clicked()
    onRightClicked: root.rightClicked()
    onWheel: (wheel) => {
      wheel.accepted = root.wheelEnabled
      if (!root.wheelEnabled)
        return
      // A touchpad sends many small turns: count whole notches.
      accumulated += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
      while (Math.abs(accumulated) >= 120) {
        const step = accumulated > 0 ? 1 : -1
        accumulated -= step * 120
        root.wheelStep(step)
      }
    }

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
      if (Math.abs(mouse.x - pressPos.x) + Math.abs(mouse.y - pressPos.y)
          > root.metrics.dragThreshold) {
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
}
