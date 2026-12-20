// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// The dark bubble with a line of text above a dock item.
DockPopup {
  id: root

  property string text

  inputTransparent: true

  Item {
    // Long window titles are cut at the bubble's maximum width. Measured
    // apart from the label, whose own width lags when it elides.
    implicitWidth: Math.min(Math.ceil(measure.advanceWidth)
                            + label.leftPadding + label.rightPadding, 480)
    implicitHeight: label.implicitHeight

    TextMetrics {
      id: measure
      font: label.font
      text: root.text
    }

    Text {
      id: label
      width: parent.width
      // Inside the bubble's margin: the text plus 3px a side.
      leftPadding: 3
      rightPadding: 3
      text: root.text
      color: root.metrics.text
      elide: Text.ElideRight
    }
  }
}
