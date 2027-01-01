// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The launcher button at the start of the dock.
Item {
  id: root

  required property DockMetrics metrics

  readonly property bool squeezable: true
  implicitWidth: metrics.cellWidth
  implicitHeight: metrics.cellHeight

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
