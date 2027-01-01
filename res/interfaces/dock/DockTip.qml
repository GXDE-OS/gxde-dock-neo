// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The dark bubble with a line of text above a dock item.
DockPopup {
  id: root

  property string text
  // A font of its own, such as a monospace one for columns of figures.
  property string fontFamily: ""

  inputTransparent: true

  Item {
    // Long window titles are cut at the bubble's maximum width. Measured
    // apart from the label, whose own width lags when it elides, and line
    // by line, for tips of several lines.
    implicitWidth: Math.min(Math.ceil(measure.implicitWidth)
                            + label.leftPadding + label.rightPadding, 480)
    implicitHeight: label.implicitHeight

    Text {
      id: measure
      visible: false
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
      font.family: root.fontFamily !== "" ? root.fontFamily : Qt.application.font.family
      elide: Text.ElideRight
    }
  }
}
