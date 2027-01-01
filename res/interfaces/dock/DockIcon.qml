// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Effects

// An icon that brightens under the pointer and can swing, as the dock's
// icons do when their app starts or wants attention.
Item {
  id: root

  // A theme icon name or an absolute file path.
  property string source
  property int size: 32
  property bool hovered: false
  readonly property bool swinging: swingAnimation.running

  // Emitted when a swing has played to its end, not when it is stopped.
  signal swingFinished()

  // Swings the icon once, unless it is swinging already.
  function swing() {
    if (!swingAnimation.running)
      swingAnimation.start()
  }

  // Puts the icon straight at once.
  function stopSwing() {
    swingAnimation.stop()
    swingProgress = 0
  }

  // The swing: the icon's angle in degrees, 20ms apart, over 1.2s. It
  // leans right, rocks left and right again, and settles.
  readonly property var swingAngles: [
    0, 0.327013, 0.987033, 1.77584, 2.61157, 3.45043, 4.26461, 5.03411,
    5.74306, 6.37782, 6.92583, 7.37484, 7.71245, 7.92557, 8, 7.86164,
    7.43184, 6.69344, 5.64142, 4.2916, 2.68986, 0.91694, -0.91694, -2.68986,
    -4.2916, -5.64142, -6.69344, -7.43184, -7.86164, -8, -7.86164, -7.43184,
    -6.69344, -5.64142, -4.2916, -2.68986, -0.91694, 0.91694, 2.68986,
    4.2916, 5.64142, 6.69344, 7.43184, 7.86164, 8, 7.93082, 7.71592, 7.34672,
    6.82071, 6.1458, 5.34493, 4.45847, 3.54153, 2.65507, 1.8542, 1.17929,
    0.653279, 0.28408, 0.0691776, 0
  ]
  // It turns about a point this far below the icon's middle.
  readonly property real swingPivotDrop: 18
  property real swingProgress: 0

  function swingAngle(progress) {
    const position = progress * 60
    const step = Math.floor(position)
    if (step >= swingAngles.length - 1)
      return swingAngles[swingAngles.length - 1]
    const from = swingAngles[step]
    return from + (swingAngles[step + 1] - from) * (position - step)
  }

  implicitWidth: size
  implicitHeight: size

  NumberAnimation {
    id: swingAnimation
    target: root
    property: "swingProgress"
    from: 0
    to: 1
    duration: 1200
    onFinished: {
      root.swingProgress = 0
      root.swingFinished()
    }
  }

  Item {
    id: body

    anchors.horizontalCenter: parent.horizontalCenter
    width: root.size
    height: root.size

    transform: Rotation {
      origin.x: body.width / 2
      origin.y: body.height / 2 + root.swingPivotDrop
      angle: root.swingAngle(root.swingProgress)
    }

    Image {
      id: image
      anchors.fill: parent
      sourceSize: Qt.size(root.size * Screen.devicePixelRatio,
                          root.size * Screen.devicePixelRatio)
      // The provider takes theme names and file paths, and falls back to a
      // generic icon when neither exists.
      source: root.source === "" ? "" : "image://icon/" + root.source
      smooth: true
      asynchronous: true
      visible: !root.hovered
    }

    MultiEffect {
      anchors.fill: image
      source: image
      visible: root.hovered
      brightness: 0.15
    }
  }
}
