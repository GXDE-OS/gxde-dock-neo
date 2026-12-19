// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// The thin strip at the end of the efficient-mode dock.
Item {
  id: root

  required property DockMetrics metrics

  implicitWidth: metrics.showDesktopWidth

  Rectangle {
    anchors.fill: parent
    anchors.leftMargin: 1
    anchors.rightMargin: 1
    color: area.pressed ? root.metrics.accent
         : area.containsMouse ? Qt.rgba(1, 1, 1, 0.2)
         : Qt.rgba(1, 1, 1, 0.1)
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: qsTr("Show Desktop")
    acceptedButtons: Qt.LeftButton
    onLeftClicked: DockActions.toggleDesktop() // qmllint disable unqualified
  }
}
