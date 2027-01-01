// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The modern panel's glass edge, on its sides away from the screen edge:
// at the outline a line clear of the panel, so what is behind it shows
// through, lit a little, and under it a soft line of light, as at the rim of a
// pane of glass. They run the whole length and round the corners; down the
// panel's ends towards the screen edge the clear line thickens back into
// the panel and the light fades out. The panel itself stops a pixel short
// of the outline there, for the clear line to take its place.
//
// Drawn for a dock at the bottom of the screen, the edge away from it on
// top; the dock turns it for the other edges.
Item {
  id: root

  property real radius: 0
  property color clearColor: Qt.rgba(1, 1, 1, 0.08)
  property color panelColor: Qt.rgba(0, 0, 0, 0.4)
  property color lightColor: Qt.rgba(1, 1, 1, 0.16)

  component Band: ShapePath {
    id: band
    required property real inset
    required property color tint
    required property color endTint
    readonly property real w: root.width
    readonly property real h: root.height
    readonly property real r: Math.max(root.radius, inset + 1)
    readonly property real outer: r - inset
    readonly property real inner: r - inset - 1

    strokeWidth: -1
    fillRule: ShapePath.WindingFill

    fillGradient: LinearGradient {
      x1: 0; y1: 0
      x2: 0; y2: band.h
      GradientStop { position: 0; color: band.tint }
      GradientStop {
        position: Math.min(1, (band.r + 1) / Math.max(1, band.h))
        color: band.tint
      }
      GradientStop { position: 1; color: band.endTint }
    }

    startX: inset; startY: h
    PathLine { x: band.inset; y: band.r }
    PathArc {
      x: band.r; y: band.inset
      radiusX: band.outer; radiusY: band.outer
    }
    PathLine { x: band.w - band.r; y: band.inset }
    PathArc {
      x: band.w - band.inset; y: band.r
      radiusX: band.outer; radiusY: band.outer
    }
    PathLine { x: band.w - band.inset; y: band.h }
    PathLine { x: band.w - band.inset - 1; y: band.h }
    PathLine { x: band.w - band.inset - 1; y: band.r }
    PathArc {
      x: band.w - band.r; y: band.inset + 1
      radiusX: band.inner; radiusY: band.inner
      direction: PathArc.Counterclockwise
    }
    PathLine { x: band.r; y: band.inset + 1 }
    PathArc {
      x: band.inset + 1; y: band.r
      radiusX: band.inner; radiusY: band.inner
      direction: PathArc.Counterclockwise
    }
    PathLine { x: band.inset + 1; y: band.h }
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    Band { inset: 0; tint: root.clearColor; endTint: root.panelColor }
    Band { inset: 1; tint: root.lightColor; endTint: "transparent" }
  }
}
