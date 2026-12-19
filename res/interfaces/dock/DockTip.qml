// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Templates as T
import QtQuick.Controls.Gxde as Gx

// The dark arrow bubble above a dock item, as in the original dock.
// It is its own window, so it may extend past the dock.
T.Popup {
  id: root

  required property DockMetrics metrics
  property string text

  // Sits centred above the parent item, the arrow pointing at it.
  // A popup window must never be empty: Wayland rejects zero sizes.
  implicitWidth: Math.max(1, Math.min(contentItem.implicitWidth, 480))
  implicitHeight: Math.max(1, contentItem.implicitHeight)
  x: parent ? Math.round((parent.width - width) / 2) : 0
  y: -height - 4
  padding: 0
  popupType: T.Popup.Window
  closePolicy: T.Popup.NoAutoClose

  background: null

  contentItem: Gx.ArrowRectangle {
    arrowDirection: Gx.ArrowRectangle.ArrowBottom
    arrowWidth: 18
    arrowHeight: 10
    radius: 6
    margin: 0
    backgroundColor: root.metrics.popupColor
    borderColor: root.metrics.popupBorder

    contentItem: Text {
      leftPadding: 12
      rightPadding: 12
      topPadding: 6
      bottomPadding: 6
      text: root.text
      color: root.metrics.text
      // Long window titles are cut at the bubble's maximum width.
      elide: Text.ElideRight
    }
  }
}
