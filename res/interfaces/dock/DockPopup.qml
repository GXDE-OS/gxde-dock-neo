// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// A bubble beside a dock item, its arrow pointing at the item, as the
// original dock's tips and previews. It is a window of its own, of tooltip
// type: on Wayland an xdg_popup without a grab, so it never takes the
// pointer or the keyboard from the dock; on X11 an override-redirect window.
// Only one is open at a time.
Window {
  id: root

  required property DockMetrics metrics
  // The item the arrow points at.
  property Item target: null
  // A tip lets the pointer through to the dock below it.
  property bool inputTransparent: false
  default property alias content: bubble.contentItem
  readonly property bool hovered: hover.hovered

  function showPopup() {
    if (!target || !target.Window.window)
      return
    if (metrics.openPopup && metrics.openPopup !== root)
      metrics.openPopup.hidePopup()
    metrics.openPopup = root
    transientParent = target.Window.window
    place()
    visible = true
  }

  function hidePopup() {
    if (!visible)
      return
    visible = false
    if (metrics.openPopup === root) {
      metrics.openPopup = null
      metrics.popupClosedAt = Date.now()
    }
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

  Gx.ArrowRectangle {
    id: bubble
    anchors.fill: parent
    arrowDirection: root.metrics.arrowDirection
    arrowWidth: 18
    arrowHeight: 10
    radius: 6
    // The original's popup frame keeps its content 8px off the edge.
    margin: 8
    backgroundColor: root.metrics.popupColor
    borderColor: root.metrics.popupBorder
  }

  HoverHandler {
    id: hover
  }
}
