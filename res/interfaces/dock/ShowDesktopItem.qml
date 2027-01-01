// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The thin strip at the end of the efficient-mode dock.
Item {
  id: root

  required property DockMetrics metrics

  implicitWidth: metrics.vertical ? metrics.thickness : metrics.showDesktopWidth
  implicitHeight: metrics.vertical ? metrics.showDesktopWidth : metrics.itemHeight

  Rectangle {
    anchors.fill: parent
    anchors.leftMargin: root.metrics.vertical ? 0 : 1
    anchors.rightMargin: root.metrics.vertical ? 0 : 1
    anchors.topMargin: root.metrics.vertical ? 1 : 0
    anchors.bottomMargin: root.metrics.vertical ? 1 : 0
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
