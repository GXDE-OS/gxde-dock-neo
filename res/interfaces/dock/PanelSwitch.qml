// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// An on/off switch for the dock's dark panels: a round track with a white
// knob that slides to the right when on.
Item {
  id: root

  property bool checked: false
  property color onColor: "#2ca7f8"
  // Room between the knob and the track's edge.
  property int knobInset: 1

  // The user flipped it; the owner sets checked from its model.
  signal toggled(bool checked)

  implicitWidth: 36
  implicitHeight: 20

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: root.checked ? root.onColor : Qt.rgba(1, 1, 1, 0.2)
    Behavior on color { ColorAnimation { duration: 150 } }
  }

  Rectangle {
    readonly property real size: root.height - 2 * root.knobInset
    x: root.checked ? root.width - root.knobInset - size : root.knobInset
    y: root.knobInset
    width: size
    height: size
    radius: size / 2
    color: "white"
    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggled(!root.checked)
  }
}
