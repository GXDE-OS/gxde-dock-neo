// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import QtQuick.Controls.impl

// An item of a DockMenu. The menu draws the highlight behind it.
T.MenuItem {
  id: control

  readonly property bool hasIcon: icon.name !== "" || icon.source.toString() !== ""
  readonly property bool iconColumn: menu && menu.hasIcons !== undefined ? menu.hasIcons : hasIcon
  readonly property color foreground: {
    if (highlighted && enabled)
      return "#ffffff"
    const base = menu && menu.textColor !== undefined ? menu.textColor : "#000000"
    return enabled ? base : Qt.alpha(base, 0.4)
  }

  implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                          implicitContentWidth + leftPadding + rightPadding)
  implicitHeight: Math.max(20, Math.ceil(metrics.height) + 8)

  // A column for the check mark, then the icons, then the text.
  leftPadding: 28 + (iconColumn ? 22 : 0)
  rightPadding: 28 + (subMenu ? 12 : 0)
  topPadding: 0
  bottomPadding: 0

  icon.width: 16
  icon.height: 16

  FontMetrics {
    id: metrics
    font: control.font
  }

  contentItem: Text {
    text: control.text
    font: control.font
    color: control.foreground
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    Behavior on color {
      ColorAnimation { duration: 150 }
    }
  }

  indicator: Shape {
    x: control.mirrored ? control.width - 14 - width / 2 : 14 - width / 2
    y: Math.round((control.height - height) / 2)
    width: 9
    height: 7
    visible: control.checkable && control.checked
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: control.foreground
      strokeWidth: 1.5
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      startX: 0.75; startY: 3.5
      PathLine { x: 3.5; y: 6.25 }
      PathLine { x: 8.25; y: 0.75 }
    }
  }

  arrow: Shape {
    x: control.mirrored ? 10 : control.width - 10 - width
    y: Math.round((control.height - height) / 2)
    width: 4
    height: 8
    visible: control.subMenu
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: control.foreground
      strokeWidth: 1
      fillColor: "transparent"
      startX: control.mirrored ? 3.5 : 0.5; startY: 0.5
      PathLine { x: control.mirrored ? 0.5 : 3.5; y: 4 }
      PathLine { x: control.mirrored ? 3.5 : 0.5; y: 7.5 }
    }
  }

  background: Item {
    implicitWidth: 162
    implicitHeight: 20

    IconImage {
      x: control.mirrored ? control.width - 28 - width : 28
      y: Math.round((parent.height - height) / 2)
      width: 16
      height: 16
      visible: control.hasIcon
      name: control.icon.name
      source: control.icon.source
      sourceSize: Qt.size(16, 16)
    }
  }
}
