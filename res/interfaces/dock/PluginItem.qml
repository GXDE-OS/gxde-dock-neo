// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// One of the original dock's plugins, as it shows in either mode: in
// efficient mode a 16px icon in a cell like the system trays', in fashion
// mode a big icon in an item like the apps'.
Item {
  id: root

  required property DockMetrics metrics
  readonly property bool fashion: metrics.fashion
  // The theme icon, a symbolic one for efficient mode.
  property string iconName
  // The icon of fashion mode, when it has a coloured one.
  property string fashionIconName: iconName
  // How big the icon is.
  property int iconSize: fashion ? Math.round(Math.min(width, height) * 0.8)
                                 : metrics.trayIconSize
  // Replaces the icon with a drawn one.
  property Component glyph: null
  // A grey plate always behind the icon, as the system monitor has.
  property bool plated: false
  property alias tipText: area.tipText
  property alias tipEnabled: area.tipEnabled
  readonly property alias area: area
  // Where the user puts it, kept as the original does: in the settings of
  // sortPlugin, under sortName and the mode, by default where sortDefaults
  // places it in fashion and in efficient mode. With no plugin it stays put.
  property string sortPlugin: ""
  property string sortName: ""
  property var sortDefaults: [1, 1]

  signal clicked()
  signal rightClicked()

  // Efficient mode's cell is as wide as a side dock, and as tall as a
  // tray cell is wide.
  implicitWidth: fashion ? metrics.cellWidth
               : metrics.vertical ? metrics.thickness : metrics.trayCellSize
  implicitHeight: fashion || !metrics.vertical ? metrics.cellHeight : metrics.trayCellSize
  readonly property bool squeezable: fashion

  // Efficient mode's hover.
  Rectangle {
    visible: !root.fashion && !root.plated && area.containsMouse
    anchors.centerIn: parent
    width: root.metrics.trayCellSize
    height: width
    radius: 6
    color: root.metrics.pluginHoverFill
  }

  Rectangle {
    visible: root.plated
    anchors.centerIn: parent
    width: root.fashion ? Math.round(Math.min(root.width, root.height) * 0.8)
                        : root.metrics.trayCellSize
    height: width
    radius: root.fashion ? 10 : 6
    color: Qt.rgba(1, 1, 1, area.pressed ? 0.05 : area.containsMouse ? 0.15 : 0.1)
  }

  Image {
    visible: root.glyph === null
    anchors.centerIn: parent
    width: root.iconSize
    height: width
    sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
    source: root.glyph !== null ? ""
          : "image://icon/" + (root.fashion ? root.fashionIconName : root.iconName)
    smooth: true
  }

  Loader {
    anchors.centerIn: parent
    sourceComponent: root.glyph
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    dragItem: root.sortPlugin !== "" ? root : null
    onLeftClicked: root.clicked()
    onRightClicked: root.rightClicked()
  }
}
