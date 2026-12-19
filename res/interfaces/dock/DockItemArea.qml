// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// Pointer handling shared by every dock item: hover state, a delayed tip,
// and clicks forwarded by button.
MouseArea {
  id: root

  required property DockMetrics metrics
  property string tipText
  property bool tipEnabled: true

  signal leftClicked()
  signal middleClicked()
  signal rightClicked()

  hoverEnabled: true
  acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

  onClicked: (mouse) => {
    tip.close()
    if (mouse.button === Qt.LeftButton)
      root.leftClicked()
    else if (mouse.button === Qt.MiddleButton)
      root.middleClicked()
    else
      root.rightClicked()
  }

  onContainsMouseChanged: {
    if (containsMouse && tipEnabled && tipText !== "")
      tipTimer.restart()
    else {
      tipTimer.stop()
      tip.close()
    }
  }

  onPressed: {
    tipTimer.stop()
    tip.close()
  }

  Timer {
    id: tipTimer
    interval: root.metrics.tipDelay
    onTriggered: tip.open()
  }

  DockTip {
    id: tip
    metrics: root.metrics
    text: root.tipText
  }
}
