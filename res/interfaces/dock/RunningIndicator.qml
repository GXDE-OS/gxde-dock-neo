// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The fashion-mode window indicator: a short bar between the icon and the
// screen edge that fades towards both ends, white for running apps and blue
// for the active one. Upright beside a side dock.
Item {
  id: root

  property bool active: false
  property bool vertical: false

  implicitWidth: vertical ? 2 : 20
  implicitHeight: vertical ? 20 : 2

  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal
      GradientStop { position: 0.0; color: root.active ? Qt.rgba(0.18, 0.66, 0.98, 0.52) : Qt.rgba(1, 1, 1, 0.22) }
      GradientStop { position: 0.5; color: root.active ? Qt.rgba(0.27, 0.78, 0.99, 0.86) : Qt.rgba(1, 1, 1, 0.59) }
      GradientStop { position: 1.0; color: root.active ? Qt.rgba(0.18, 0.66, 0.98, 0.52) : Qt.rgba(1, 1, 1, 0.22) }
    }
  }
}
