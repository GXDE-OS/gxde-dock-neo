// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Controls.Gxde as Gx

// A bubble beside a dock item, its arrow pointing at the item, as the
// original dock's tips and previews. It is a window of its own, of tooltip
// type: on Wayland an xdg_popup without a grab, so it never takes the
// pointer or the keyboard from the dock; on X11 an override-redirect window.
// Only one is open at a time.
//
// In the GXDE look its border is lit from the arrow, where the bubble meets
// the item, fading along the sides as the dock's light fades into the
// screen; it comes out of the dock and goes back into it.
Window {
  id: root

  required property DockMetrics metrics
  // The item the arrow points at.
  property Item target: null
  // A tip lets the pointer through to the dock below it.
  property bool inputTransparent: false
  default property alias content: bubble.contentItem
  readonly property bool hovered: hover.hovered
  readonly property bool animated: metrics.modern

  function showPopup() {
    if (!target || !target.Window.window)
      return
    if (metrics.openPopup && metrics.openPopup !== root)
      metrics.openPopup.hidePopup()
    metrics.openPopup = root
    transientParent = target.Window.window
    place()
    const opening = !visible || hideAnimation.running
    hideAnimation.stop()
    visible = true
    if (animated && opening)
      showAnimation.restart()
    else if (!showAnimation.running)
      frame.settle()
  }

  function hidePopup() {
    if (!visible || hideAnimation.running)
      return
    if (metrics.openPopup === root) {
      metrics.openPopup = null
      metrics.popupClosedAt = Date.now()
    }
    showAnimation.stop()
    if (animated)
      hideAnimation.restart()
    else
      visible = false
  }

  // Beside the dock, centred on the target and kept on the screen; the
  // arrow follows the target when the bubble is pushed aside. Its tip ends
  // 2px off the item.
  function place() {
    if (!target || !target.Window.window)
      return
    const spot = metrics.placeBeside(target, width, height, 2)
    x = spot.x
    y = spot.y
    bubble.arrowPosition = spot.arrow
  }

  flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
         | (inputTransparent ? Qt.WindowTransparentForInput : 0)
  color: "transparent"
  width: Math.max(1, bubble.implicitWidth)
  height: Math.max(1, bubble.implicitHeight)
  onWidthChanged: if (visible) place()
  onHeightChanged: if (visible) place()

  // The bubble, moved towards the dock and faded while it comes and goes.
  Item {
    id: frame

    // 0 out in the dock, 1 in place.
    property real presence: 1
    // How far the light along the border has spread from the arrow, 0 to 1.
    property real spread: 1

    function settle() {
      presence = 1
      spread = 1
    }

    // Towards the dock, by this much when out.
    readonly property real travel: 6 * (1 - presence)
    readonly property int edge: root.metrics.arrowDirection

    anchors.fill: parent
    opacity: presence
    transform: Translate {
      x: frame.edge === Gx.ArrowRectangle.ArrowLeft ? -frame.travel
       : frame.edge === Gx.ArrowRectangle.ArrowRight ? frame.travel : 0
      y: frame.edge === Gx.ArrowRectangle.ArrowTop ? -frame.travel
       : frame.edge === Gx.ArrowRectangle.ArrowBottom ? frame.travel : 0
    }

    Gx.ArrowRectangle {
      id: bubble
      anchors.fill: parent
      arrowDirection: root.metrics.arrowDirection
      arrowWidth: root.metrics.popupArrowWidth
      arrowHeight: 10
      radius: root.metrics.popupRadius
      // The original's popup frame keeps its content 8px off the edge.
      margin: 8
      backgroundColor: root.metrics.popupColor
      // The GXDE look draws its own border over it.
      borderColor: root.animated ? "transparent" : root.metrics.popupBorder
    }

    // The GXDE border: light entering at the arrow's tip.
    Canvas {
      id: rim

      // The arrow's tip, where the light comes from. It slides along when
      // the bubble points at another item.
      readonly property real tipAlong: bubble.arrowPosition >= 0 ? bubble.arrowPosition
        : (bubble.vertical ? width : height) / 2
      property real tip: tipAlong
      Behavior on tip {
        enabled: root.animated && root.visible
        NumberAnimation { duration: root.metrics.styleDuration; easing.type: Easing.OutCubic }
      }
      readonly property real lightX: bubble.vertical ? tip
        : frame.edge === Gx.ArrowRectangle.ArrowRight ? width : 0
      readonly property real lightY: !bubble.vertical ? tip
        : frame.edge === Gx.ArrowRectangle.ArrowBottom ? height : 0
      // Far enough to light the whole border faintly.
      readonly property real reach: Math.max(width, height) * 0.75 * Math.max(0.05, frame.spread)
      readonly property string outline: bubble.outlinePath()

      visible: root.animated
      anchors.fill: parent
      antialiasing: true

      onLightXChanged: requestPaint()
      onLightYChanged: requestPaint()
      onReachChanged: requestPaint()
      onOutlineChanged: requestPaint()

      onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        if (width <= 0 || height <= 0)
          return
        const light = ctx.createRadialGradient(lightX, lightY, 0, lightX, lightY, reach)
        light.addColorStop(0, "rgba(255, 255, 255, 0.7)")
        light.addColorStop(0.3, "rgba(255, 255, 255, 0.28)")
        light.addColorStop(1, "rgba(255, 255, 255, 0.08)")
        // Just inside the outline, on the bubble: on its edge it would
        // blend away into what is behind it.
        ctx.path = outline
        ctx.clip()
        ctx.path = outline
        ctx.strokeStyle = light
        // Half of it is clipped away: a whole pixel inside the outline.
        ctx.lineWidth = 3
        ctx.stroke()
      }
    }
  }

  ParallelAnimation {
    id: showAnimation
    NumberAnimation {
      target: frame; property: "presence"; from: 0; to: 1
      duration: 160; easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: frame; property: "spread"; from: 0; to: 1
      duration: 360; easing.type: Easing.OutCubic
    }
  }

  NumberAnimation {
    id: hideAnimation
    target: frame; property: "presence"; to: 0
    duration: 120; easing.type: Easing.InCubic
    onFinished: root.visible = false
  }

  HoverHandler {
    id: hover
  }
}
