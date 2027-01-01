// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The round close button on a window preview card.
Item {
  id: root

  signal clicked()

  implicitWidth: 24
  implicitHeight: 24

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    color: Qt.rgba(70 / 255, 70 / 255, 70 / 255,
                   area.pressed ? 1 : area.containsMouse ? 0.85 : 0.6)
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: Qt.rgba(1, 1, 1, 0.8)
      strokeWidth: 1.5
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      startX: 8; startY: 8
      PathLine { x: 16; y: 16 }
      PathMove { x: 16; y: 8 }
      PathLine { x: 8; y: 16 }
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    onClicked: root.clicked()
  }
}
