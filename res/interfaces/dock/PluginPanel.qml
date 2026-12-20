// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Templates as T
import QtQuick.Controls.Gxde as Gx

// The panel a plugin opens on a click, such as the volume or the Wi-Fi
// list: a bubble above the item, its arrow pointing at it. Unlike a tip it
// is a popup with a grab, so it takes clicks and keys, and a click anywhere
// else closes it.
//
// A Wayland popup cannot be moved once open, and a panel may grow while it
// shows, as networks and devices come in range. So the window is as tall as
// the panel may get and stays put; the bubble sits at its bottom, and the
// window is cut down to the bubble, so the rest of it lets clicks through.
T.Popup {
  id: control

  required property DockMetrics metrics
  // The item the arrow points at.
  property Item target: null
  // Whether the content should exist: from just before the panel opens,
  // so its size is known when it is placed, until it closes.
  property bool active: false
  // When the panel last closed: a press outside that closes it would
  // otherwise open it again as a click on its own item.
  property double closedAt: 0
  // The tallest the window gets, frame included.
  property int maximumHeight: 640
  default property alias content: bubble.contentItem

  readonly property bool wayland: Qt.platform.pluginName.startsWith("wayland")
  // The window's height, fixed while the panel shows.
  property int windowHeight: 0

  // Qt opens a window popup at the corner of the item it belongs to,
  // whatever position it is given: the panel belongs to this point, put
  // where its corner goes. On X11 the window is also moved there once open.
  readonly property Item anchorPoint: Item {
    width: 1
    height: 1
  }

  // Opens the panel, or closes it when it is open.
  function toggle(item) {
    if (opened) {
      close()
      return
    }
    if (Date.now() - closedAt < 300 && target === item)
      return
    target = item
    if (metrics.openPopup)
      metrics.openPopup.hidePopup()
    active = true
    place()
    parent = anchorPoint
    open()
  }

  // Centred above the target, kept on the screen; the arrow follows the
  // target when the bubble is pushed aside.
  function place() {
    if (!target || !target.Window.window)
      return
    const anchor = target.mapToGlobal(target.width / 2, 0)
    const screen = DockWindow.screenGeometry // qmllint disable unqualified
    const edge = 4
    const width = bubble.implicitWidth
    const left = Math.max(screen.x + edge,
                          Math.min(Math.round(anchor.x - width / 2),
                                   screen.x + screen.width - width - edge))
    // The arrow's tip ends 2px above the item, as a tip's does.
    const bottom = Math.round(anchor.y) - 2
    windowHeight = Math.max(Math.ceil(bubble.implicitHeight),
                            Math.min(maximumHeight, bottom - screen.y - edge))
    anchorPoint.parent = target
    anchorPoint.x = Math.round(left - (anchor.x - target.width / 2))
    anchorPoint.y = -2 - windowHeight
    bubble.arrowPosition = Math.round(anchor.x - left)
  }

  function updateMask() {
    const window = bubble.Window.window
    if (!opened || !window || (target && window === target.Window.window))
      return
    DockWindow.setWindowRect(window, Qt.rect(bubble.x, bubble.y, bubble.width, bubble.height)) // qmllint disable unqualified
  }

  popupType: T.Popup.Window
  padding: 0
  margins: -1
  closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
  implicitWidth: bubble.implicitWidth
  implicitHeight: windowHeight
  onOpened: {
    metrics.menuOpen = true
    const window = bubble.Window.window
    if (!wayland && window) {
      const point = anchorPoint.mapToGlobal(0, 0)
      window.x = Math.round(point.x)
      window.y = Math.round(point.y)
    }
    updateMask()
  }
  onClosed: {
    metrics.menuOpen = false
    closedAt = Date.now()
    active = false
  }

  background: null
  contentItem: Item {
    // Where the window is cut away nothing is drawn, but on X11 the grab
    // still brings presses there: they are outside the panel.
    MouseArea {
      anchors.fill: parent
      onPressed: control.close()
    }
    // Presses on the bubble stay in the panel.
    MouseArea {
      x: bubble.x
      y: bubble.y
      width: bubble.width
      height: bubble.height
    }

    Gx.ArrowRectangle {
      id: bubble
      y: parent.height - height
      width: implicitWidth
      height: implicitHeight
      arrowDirection: Gx.ArrowRectangle.ArrowBottom
      arrowWidth: 18
      arrowHeight: 10
      radius: 6
      // The original's popup frame keeps its content 8px off the edge.
      margin: 8
      backgroundColor: control.metrics.popupColor
      borderColor: control.metrics.popupBorder
      onXChanged: control.updateMask()
      onYChanged: control.updateMask()
      onWidthChanged: control.updateMask()
      onHeightChanged: control.updateMask()
    }
  }
}
