// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// One system item of the efficient-mode tray: a 16px status icon in a 26px
// cell, optionally followed by a short text such as the battery level.
Item {
  id: root

  required property DockMetrics metrics
  property string iconName
  property string label
  // Size of the theme icon inside the 16px icon box.
  property int iconSize: metrics.trayIconSize
  // Replaces the theme icon with a drawn one.
  property Component glyph: null
  property alias tipText: area.tipText

  signal clicked()

  // A labelled item is at least as wide as the original battery item.
  implicitWidth: label === "" ? metrics.trayCellSize
    : Math.max(60, metrics.trayCellSize + Math.ceil(labelText.implicitWidth) + 8)
  implicitHeight: metrics.itemHeight

  Rectangle {
    visible: area.containsMouse
    anchors.centerIn: parent
    width: parent.width
    height: root.metrics.trayCellSize
    radius: 6
    color: root.metrics.pluginHoverFill
  }

  Image {
    id: icon
    x: Math.round((root.metrics.trayCellSize - width) / 2)
    y: Math.round((root.height - height) / 2)
    visible: root.glyph === null
    width: root.iconSize
    height: width
    sourceSize: Qt.size(width * Screen.devicePixelRatio,
                        height * Screen.devicePixelRatio)
    source: root.iconName === "" ? "" : "image://icon/" + root.iconName
    smooth: true
  }

  Loader {
    x: Math.round((root.metrics.trayCellSize - width) / 2)
    y: Math.round((root.height - height) / 2)
    sourceComponent: root.glyph
  }

  Text {
    id: labelText
    visible: root.label !== ""
    x: root.metrics.trayCellSize - 2
    anchors.verticalCenter: parent.verticalCenter
    text: root.label
    color: root.metrics.text
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    acceptedButtons: Qt.LeftButton
    onLeftClicked: root.clicked()
  }
}
