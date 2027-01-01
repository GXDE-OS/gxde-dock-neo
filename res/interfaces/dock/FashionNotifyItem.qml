// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The fashion mode's notification item: a blue bell on a white disc, as big
// as the clock's dial. A click opens the notification center.
Item {
  id: root

  required property DockMetrics metrics
  property string sortPlugin: "notify"
  property string sortName: "pos_notify"
  property var sortDefaults: [2, 5]

  readonly property bool squeezable: true
  implicitWidth: metrics.cellWidth
  implicitHeight: metrics.cellHeight

  Item {
    id: dial
    readonly property real size: Math.min(root.width, root.height) * 0.8
    anchors.centerIn: parent
    width: size
    height: size

    // A soft shadow under the disc, then the disc.
    Rectangle {
      anchors.centerIn: parent
      anchors.verticalCenterOffset: dial.size / 48
      width: dial.size * 42 / 48
      height: width
      radius: width / 2
      color: Qt.rgba(0, 0, 0, 0.2)
    }
    Rectangle {
      anchors.centerIn: parent
      width: dial.size * 42 / 48
      height: width
      radius: width / 2
      color: "white"
    }

    // The bell, drawn on a 48 unit grid: a dome flaring to a flat rim,
    // and a half-round clapper below it.
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        scale: Qt.size(dial.size / 48, dial.size / 48)
        strokeColor: "transparent"
        fillColor: "#0c8cff"
        PathSvg {
          path: "M 24 11.5 C 28.2 11.5 31 15 31.2 19.4 C 31.5 24.6 32.6 28.4 35 31.8 "
                + "L 13 31.8 C 15.4 28.4 16.5 24.6 16.8 19.4 C 17 15 19.8 11.5 24 11.5 Z "
                + "M 20.9 33.4 L 27.1 33.4 A 3.1 3.1 0 0 1 20.9 33.4 Z"
        }
      }
    }
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: qsTr("Notify")
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    dragItem: root
    onLeftClicked: DockActions.showNotifications() // qmllint disable unqualified
    onRightClicked: menu.openAt(area, area.mouseX, area.mouseY)
  }

  DockMenu {
    id: menu
    onOpened: root.metrics.menuOpen = true
    onClosed: root.metrics.menuOpen = false
    DockMenuItem {
      text: qsTr("Open Control Center")
      onTriggered: DockActions.showControlCenter() // qmllint disable unqualified
    }
  }
}
