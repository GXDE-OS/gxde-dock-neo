// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// Pointer handling shared by every dock item: hover state, a delayed tip,
// and clicks forwarded by button.
MouseArea {
  id: root

  required property DockMetrics metrics
  property string tipText
  property string tipFontFamily: ""
  property bool tipEnabled: true
  // Set by an item that dragged with the press, so its release is no click.
  property bool suppressClick: false

  signal leftClicked()
  signal middleClicked()
  signal rightClicked()
  // The pointer rested on the item long enough for a popup. Items with
  // something else than a tip to show (window previews) take it from here.
  signal hoverHeld()

  readonly property bool popupAllowed: containsMouse && !metrics.menuOpen
                                       && !metrics.dragging

  // The tip's window is made the first time it shows: a window for every
  // item would make each rebuild of the dock, such as a change of mode,
  // slow.
  property DockTip tip: null

  function hideTip() {
    tipTimer.stop()
    if (tip)
      tip.hidePopup()
  }

  hoverEnabled: true
  acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

  onClicked: (mouse) => {
    hideTip()
    if (suppressClick) {
      suppressClick = false
      return
    }
    if (mouse.button === Qt.LeftButton)
      root.leftClicked()
    else if (mouse.button === Qt.MiddleButton)
      root.middleClicked()
    else
      root.rightClicked()
  }

  onPopupAllowedChanged: {
    if (popupAllowed) {
      // Another item's popup was just open: follow the pointer at once.
      const switching = metrics.openPopup !== null
          || Date.now() - metrics.popupClosedAt < metrics.previewHideDelay
      tipTimer.interval = switching ? metrics.tipSwitchDelay : metrics.tipDelay
      tipTimer.restart()
    } else {
      hideTip()
    }
  }

  onPressed: {
    hideTip()
    // A drag released away from the item leaves no click to clear it.
    suppressClick = false
  }

  Timer {
    id: tipTimer
    onTriggered: {
      root.hoverHeld()
      if (root.tipEnabled && root.tipText !== "") {
        if (!root.tip)
          root.tip = tipComponent.createObject(root)
        root.tip.showPopup()
      }
    }
  }

  Component {
    id: tipComponent
    DockTip {
      metrics: root.metrics
      target: root
      text: root.tipText
      fontFamily: root.tipFontFamily
    }
  }
}
