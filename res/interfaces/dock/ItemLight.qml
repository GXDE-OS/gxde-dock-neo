// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The GXDE look's mark of an item: light from the screen edge. Fashion:
// a glow rising from the edge under the icon, with the original's
// indicator bar at its core for a running app. Efficient: the original's
// cell, filled with light that rises from a line along the edge and fades
// into the screen. Blue for the active app, orange for one that wants
// attention, white otherwise; faint under the pointer alone.
Item {
  id: root

  required property DockMetrics metrics
  property bool hovered: false
  property bool running: false
  property bool active: false
  property bool attention: false

  readonly property string edge: metrics.position
  readonly property bool vertical: metrics.vertical
  // The light's colour, and how strong it is, 0 to 1.
  readonly property color tint: active ? metrics.accent
                              : attention ? metrics.attention
                              : "white"
  property real strength: (active || attention ? 1 : running ? 0.45 : 0)
                          + (hovered ? 0.3 : 0)
  Behavior on strength {
    NumberAnimation { duration: root.metrics.styleDuration; easing.type: Easing.OutCubic }
  }

  function tinted(alpha) {
    return Qt.rgba(tint.r, tint.g, tint.b, Math.min(1, alpha))
  }

  anchors.fill: parent
  visible: metrics.modern

  // Efficient: the cell, lit from its edge.
  Rectangle {
    id: cell
    // The edge at the start of the gradient.
    readonly property bool edgeFirst: root.edge === "top" || root.edge === "left"
    // An active app's light is the original's cell, a little stronger.
    readonly property real peak: root.strength * (root.active || root.attention ? 0.45 : 0.32)
    visible: !root.metrics.fashion && root.strength > 0
    anchors.fill: parent
    anchors.margins: 1
    gradient: Gradient {
      orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical
      GradientStop { position: 0; color: root.tinted(cell.edgeFirst ? cell.peak : cell.peak * 0.12) }
      GradientStop { position: 1; color: root.tinted(cell.edgeFirst ? cell.peak * 0.12 : cell.peak) }
    }

    // Where the light comes from: the original's line along the edge,
    // thin and white for a running app.
    Rectangle {
      readonly property int thickness: root.active || root.attention
        ? root.metrics.activeLineWidth : 1
      visible: root.running || root.active
      x: root.edge === "right" ? parent.width - width : 0
      y: root.edge === "bottom" ? parent.height - height : 0
      width: root.vertical ? thickness : parent.width
      height: root.vertical ? parent.height : thickness
      color: root.active || root.attention ? root.tint : Qt.rgba(1, 1, 1, 0.45)
    }
  }

  // Fashion: a glow rising from the edge, half an ellipse.
  Canvas {
    id: glowCanvas
    visible: root.metrics.fashion && root.strength > 0
    anchors.fill: parent
    opacity: Math.min(1, root.strength)
    antialiasing: true

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Connections {
      target: root
      function onTintChanged() { glowCanvas.requestPaint() }
      function onEdgeChanged() { glowCanvas.requestPaint() }
    }

    onPaint: {
      const ctx = getContext("2d")
      ctx.reset()
      if (width <= 0 || height <= 0)
        return
      const along = (root.vertical ? height : width) * root.metrics.glowLength / 2
      const reach = (root.vertical ? width : height) * root.metrics.glowReach
      ctx.save()
      switch (root.edge) {
      case "top": ctx.translate(width / 2, 0); ctx.scale(along, reach); break
      case "left": ctx.translate(0, height / 2); ctx.scale(reach, along); break
      case "right": ctx.translate(width, height / 2); ctx.scale(reach, along); break
      default: ctx.translate(width / 2, height); ctx.scale(along, reach)
      }
      const light = ctx.createRadialGradient(0, 0, 0, 0, 0, 1)
      light.addColorStop(0, root.tinted(0.6))
      light.addColorStop(0.4, root.tinted(0.26))
      light.addColorStop(1, root.tinted(0))
      ctx.fillStyle = light
      ctx.fillRect(-1, -1, 2, 2)
      ctx.restore()
    }
  }

  // At its core, the original's indicator bar, 1px off the screen edge.
  RunningIndicator {
    visible: root.metrics.fashion && root.running
    active: root.active
    vertical: root.vertical
    x: !root.vertical ? Math.round((parent.width - width) / 2)
     : root.edge === "left" ? 1 : parent.width - width - 1
    y: root.vertical ? Math.round((parent.height - height) / 2)
     : root.edge === "top" ? 1 : parent.height - height - 1
  }
}
