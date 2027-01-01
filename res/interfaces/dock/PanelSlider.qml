// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Effects

// A volume slider in the look of the dock's dark panels: a 2px groove, blue
// up to a round grey knob. A press moves the knob to the pointer, a drag
// carries it, the wheel steps it.
Item {
  id: root

  property real from: 0
  property real to: 100
  // Moves the knob; set by the owner from its model.
  property real value: 0
  property real wheelStep: 1
  readonly property bool pressed: area.pressed

  // The user moved the knob to this value.
  signal moved(real value)

  readonly property int inset: 8
  readonly property int knobSize: 16
  readonly property real position: to > from
    ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
  readonly property real knobX: inset + position * (width - 2 * inset)

  function valueAt(x) {
    const ratio = (x - inset) / Math.max(1, width - 2 * inset)
    return from + Math.max(0, Math.min(1, ratio)) * (to - from)
  }

  function step(delta) {
    root.moved(Math.max(from, Math.min(to, value + delta)))
  }

  implicitHeight: 22

  // The groove: blue up to the knob, faint after it.
  Rectangle {
    x: root.inset
    y: Math.floor(root.height / 2) - 1
    width: Math.max(0, Math.round(root.knobX) - x)
    height: 2
    color: "#2ca7f8"
  }
  Rectangle {
    x: Math.round(root.knobX)
    y: Math.floor(root.height / 2) - 1
    width: Math.max(0, root.width - root.inset - x)
    height: 2
    color: Qt.rgba(1, 1, 1, 0.2)
  }

  Item {
    id: knob
    x: Math.round(root.knobX - width / 2)
    y: Math.floor(root.height / 2) - height / 2
    width: root.knobSize
    height: root.knobSize
    layer.enabled: true
    layer.effect: MultiEffect {
      shadowEnabled: true
      shadowColor: Qt.rgba(0, 0, 0, 0.35)
      shadowVerticalOffset: 1
      shadowBlur: 0.2
    }

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      gradient: Gradient {
        GradientStop { position: 0; color: Qt.rgba(125 / 255, 125 / 255, 125 / 255, 1) }
        GradientStop { position: 1; color: Qt.rgba(112 / 255, 112 / 255, 112 / 255, 1) }
      }
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    preventStealing: true
    onPressed: (mouse) => root.moved(root.valueAt(mouse.x))
    onPositionChanged: (mouse) => {
      if (pressed)
        root.moved(root.valueAt(mouse.x))
    }
    onWheel: (wheel) => {
      const delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
      if (delta !== 0)
        root.step(delta > 0 ? root.wheelStep : -root.wheelStep)
    }
  }
}
