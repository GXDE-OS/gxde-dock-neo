// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// The fashion-mode window indicator: a short bar under the icon that fades
// towards both ends, white for running apps and blue for the active one.
Item {
  id: root

  property bool active: false

  implicitWidth: 20
  implicitHeight: 2

  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0.0; color: root.active ? Qt.rgba(0.18, 0.66, 0.98, 0.52) : Qt.rgba(1, 1, 1, 0.22) }
      GradientStop { position: 0.5; color: root.active ? Qt.rgba(0.27, 0.78, 0.99, 0.86) : Qt.rgba(1, 1, 1, 0.59) }
      GradientStop { position: 1.0; color: root.active ? Qt.rgba(0.18, 0.66, 0.98, 0.52) : Qt.rgba(1, 1, 1, 0.22) }
    }
  }
}
