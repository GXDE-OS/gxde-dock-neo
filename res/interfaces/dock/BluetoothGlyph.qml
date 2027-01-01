// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The bluetooth status glyph of the original dock: the bluetooth rune in a
// thin capsule, drawn in a 16x16 box with 1px lines.
Item {
  id: root

  property color color: "white"
  property bool on: true

  implicitWidth: 16
  implicitHeight: 16
  opacity: on ? 1 : 0.4

  Rectangle {
    x: 2
    y: 0.5
    width: 12
    height: 15
    radius: 6
    color: "transparent"
    border.width: 1
    border.color: root.color
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: root.color
      strokeWidth: 1
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin

      // Lower-left arm, up through the spine, the two tips, upper-left arm.
      startX: 5.5; startY: 5.5
      PathLine { x: 10.5; y: 10 }
      PathLine { x: 8; y: 12.5 }
      PathLine { x: 8; y: 3.5 }
      PathLine { x: 10.5; y: 6 }
      PathLine { x: 5.5; y: 10.5 }
    }
  }
}
