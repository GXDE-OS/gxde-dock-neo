// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// The launcher button at the start of the dock.
Item {
  id: root

  required property DockMetrics metrics

  implicitWidth: metrics.itemWidth
  implicitHeight: metrics.itemHeight

  ItemLight {
    metrics: root.metrics
    hovered: area.containsMouse
  }

  DockIcon {
    anchors.centerIn: parent
    size: root.metrics.launcherIconSize
    source: "deepin-launcher"
    hovered: area.containsMouse
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: qsTr("Launcher")
    acceptedButtons: Qt.LeftButton
    onLeftClicked: DockActions.toggleLauncher() // qmllint disable unqualified
  }
}
