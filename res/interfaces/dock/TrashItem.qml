// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The fashion mode's trash: empty or full, opened by a click, emptied from
// its menu, and files dropped on it go to it.
Item {
  id: root

  required property DockMetrics metrics
  property string sortPlugin: "trash"
  property string sortName: "pos_trash"
  property var sortDefaults: [-1, -1]

  // qmllint disable unqualified
  readonly property int count: TrashInfo.count
  // qmllint enable unqualified

  readonly property bool squeezable: true
  implicitWidth: metrics.cellWidth
  implicitHeight: metrics.cellHeight

  ItemLight {
    metrics: root.metrics
    hovered: area.containsMouse
  }

  Image {
    anchors.centerIn: parent
    width: root.metrics.iconSize
    height: width
    sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
    source: "image://icon/" + (root.count > 0 ? "user-trash-full" : "user-trash")
    smooth: true
    // Files held over it.
    scale: drop.containsDrag ? 1.1 : 1
    Behavior on scale { NumberAnimation { duration: 120 } }
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: root.count === 0 ? qsTr("Trash")
           : root.count === 1 ? qsTr("Trash - %1 file").arg(root.count)
           : qsTr("Trash - %1 files").arg(root.count)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    dragItem: root
    onLeftClicked: TrashInfo.open() // qmllint disable unqualified
    onRightClicked: menu.openAt(area, area.mouseX, area.mouseY)
  }

  DropArea {
    id: drop
    anchors.fill: parent
    keys: ["text/uri-list"]
    onDropped: (event) => {
      const urls = []
      for (const url of event.urls)
        urls.push(url.toString())
      TrashInfo.moveToTrash(urls) // qmllint disable unqualified
      event.acceptProposedAction()
    }
  }

  DockMenu {
    id: menu
    onOpened: root.metrics.menuOpen = true
    onClosed: root.metrics.menuOpen = false
    // qmllint disable unqualified
    DockMenuItem {
      text: qsTr("Open")
      onTriggered: TrashInfo.open()
    }
    DockMenuItem {
      enabled: root.count > 0
      text: qsTr("Empty")
      onTriggered: TrashInfo.empty()
    }
    // qmllint enable unqualified
  }
}
