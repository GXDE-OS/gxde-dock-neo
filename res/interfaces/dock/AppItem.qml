// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// One app on the dock. Efficient mode marks running and active apps with a
// tinted cell, fashion mode with a bar under the icon.
Item {
  id: root

  required property DockMetrics metrics
  required property var taskModel

  // Model roles.
  required property int index
  required property string name
  required property string iconName
  required property string title
  required property bool docked
  required property int windowCount
  required property bool active
  required property bool attention
  required property bool launching

  readonly property bool running: windowCount > 0

  implicitWidth: metrics.itemWidth
  implicitHeight: metrics.itemHeight

  // Efficient mode cell.
  Rectangle {
    id: cell
    visible: !root.metrics.fashion && (root.running || root.active)
    anchors.fill: parent
    anchors.margins: 1
    color: root.active ? root.metrics.activeFill
         : root.attention ? root.metrics.attentionFill
         : root.metrics.runningFill

    Rectangle {
      visible: root.active
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: root.metrics.activeLineWidth
      color: root.metrics.accent
    }
  }

  // Fashion mode indicator.
  RunningIndicator {
    visible: root.metrics.fashion && root.running
    active: root.active
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 1
  }

  DockIcon {
    anchors.centerIn: parent
    size: root.metrics.appIconSize
    source: root.iconName
    hovered: area.containsMouse
    bouncing: root.launching
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: root.running ? root.title : root.name
    tipEnabled: !menu.opened

    onLeftClicked: root.taskModel.activate(root.index)
    onMiddleClicked: root.taskModel.launch(root.index)
    onRightClicked: menu.popup()
  }

  Gx.Menu {
    id: menu

    Gx.MenuItem {
      text: root.running ? qsTr("Open new window") : qsTr("Open")
      onTriggered: root.taskModel.launch(root.index)
    }
    Gx.MenuSeparator {}
    Gx.MenuItem {
      text: root.docked ? qsTr("Undock") : qsTr("Dock")
      onTriggered: root.taskModel.setDocked(root.index, !root.docked)
    }
    Gx.MenuItem {
      text: qsTr("Close All")
      visible: root.running
      height: visible ? implicitHeight : 0
      onTriggered: root.taskModel.closeAll(root.index)
    }
  }
}
