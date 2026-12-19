// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Effects

// An icon that brightens under the pointer and can hop while its app starts.
Item {
  id: root

  // A theme icon name or an absolute file path.
  property string source
  property int size: 32
  property bool hovered: false
  property bool bouncing: false

  implicitWidth: size
  implicitHeight: size

  Image {
    id: image
    anchors.horizontalCenter: parent.horizontalCenter
    y: 0
    width: root.size
    height: root.size
    sourceSize: Qt.size(root.size * Screen.devicePixelRatio,
                        root.size * Screen.devicePixelRatio)
    // The provider takes theme names and file paths, and falls back to a
    // generic icon when neither exists.
    source: root.source === "" ? "" : "image://icon/" + root.source
    smooth: true
    asynchronous: true
    visible: !root.hovered

    SequentialAnimation on y {
      running: root.bouncing
      loops: Animation.Infinite
      alwaysRunToEnd: true
      NumberAnimation { to: -root.size * 0.25; duration: 300; easing.type: Easing.OutQuad }
      NumberAnimation { to: 0; duration: 300; easing.type: Easing.InQuad }
    }
  }

  MultiEffect {
    anchors.fill: image
    source: image
    visible: root.hovered
    brightness: 0.15
  }
}
