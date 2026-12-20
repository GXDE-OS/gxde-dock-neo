// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// A bubble above a dock item, its arrow pointing at the item, as the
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

  // Centred above the target, kept on the screen; the arrow follows the
  // target when the bubble is pushed aside.
  function place() {
    if (!target || !target.Window.window)
      return
    const anchor = target.mapToGlobal(target.width / 2, 0)
    const screen = DockWindow.screenGeometry // qmllint disable unqualified
    const edge = 4
    const left = Math.round(anchor.x - width / 2)
    x = Math.max(screen.x + edge, Math.min(left, screen.x + screen.width - width - edge))
    // The arrow's tip ends 2px above the item.
    y = Math.round(anchor.y - 2 - height)
    bubble.arrowPosition = Math.round(anchor.x - x)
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
    arrowDirection: Gx.ArrowRectangle.ArrowBottom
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
