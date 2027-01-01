// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import QtQuick.Controls.impl

// An item of a DockMenu, in the look its menu gives. The menu draws the
// highlight behind it.
T.MenuItem {
  id: control

  readonly property MenuLookBase look: menu && menu.look ? menu.look : MenuLook

  // The item of a submenu that is not listed keeps no height: a menu counts
  // its items as hidden until it shows.
  readonly property bool listed: !subMenu || subMenu.listed !== false
  visible: listed
  height: listed ? implicitHeight : 0

  readonly property bool dtk2: control.look.dtk2
  readonly property bool hasIcon: icon.name !== "" || icon.source.toString() !== ""
  readonly property bool iconColumn: menu && menu.hasIcons !== undefined ? menu.hasIcons : hasIcon
  readonly property bool checkColumn: menu && menu.hasCheckable !== undefined ? menu.hasCheckable : checkable
  readonly property color foreground: {
    if (highlighted && enabled)
      return control.look.highlightedTextColor
    return enabled ? control.look.textColor : Qt.alpha(control.look.textColor, 0.4)
  }
  // The colour of the check mark and the submenu arrow.
  readonly property color glyph: {
    if (highlighted && enabled)
      return control.look.highlightedTextColor
    if (dtk2 && !control.look.dark)
      return "#303030"
    return foreground
  }
  // Where the check mark and the icons go, by the middle of their column.
  // A DTK2 menu that has both puts the icons right of the check marks.
  readonly property real iconCenter: dtk2 ? (iconColumn && checkColumn ? 28 : 14) : 36

  implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                          implicitContentWidth + leftPadding + rightPadding)
  implicitHeight: control.look.itemHeight(metrics.height)

  leftPadding: dtk2 ? (iconColumn && checkColumn ? 39 : 27) : 28 + (iconColumn ? 22 : 0)
  rightPadding: dtk2 ? 30 + (subMenu ? 12 : 0) + (checkColumn ? 22 : 0)
                     : 28 + (subMenu ? 12 : 0)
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
    // Unset, Arabic would go to the right, where the items do not line up.
    horizontalAlignment: Text.AlignLeft
    verticalAlignment: Text.AlignVCenter
    Behavior on color {
      enabled: !control.dtk2
      ColorAnimation { duration: 150 }
    }
  }

  // A tick: in a DTK2 menu 10 by 9 from 10px in, otherwise centred at 14px.
  indicator: Shape {
    readonly property real inset: control.dtk2 ? 10 : 14 - width / 2

    x: control.mirrored ? control.width - inset - width : inset
    y: control.dtk2 ? Math.floor(control.height / 2) - 4
                    : Math.round((control.height - height) / 2)
    width: control.dtk2 ? 10 : 9
    height: control.dtk2 ? 9 : 7
    visible: control.checkable && control.checked
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: control.glyph
      strokeWidth: control.dtk2 ? 1.2 : 1.5
      fillColor: "transparent"
      capStyle: control.dtk2 ? ShapePath.FlatCap : ShapePath.RoundCap
      joinStyle: control.dtk2 ? ShapePath.MiterJoin : ShapePath.RoundJoin
      startX: control.dtk2 ? 0.6 : 0.75
      startY: control.dtk2 ? 5.06 : 3.5
      PathLine {
        x: control.dtk2 ? 3.26 : 3.5
        y: control.dtk2 ? 7.89 : 6.25
      }
      PathLine {
        x: control.dtk2 ? 8.64 : 8.25
        y: control.dtk2 ? 1 : 0.75
      }
    }
  }

  // A chevron: in a DTK2 menu 6 by 8 from 10px before the right edge.
  arrow: Shape {
    readonly property real gap: 10

    x: control.mirrored ? gap - width : control.width - gap
    y: control.dtk2 ? Math.floor(control.height / 2) - 3
                    : Math.round((control.height - height) / 2)
    width: control.dtk2 ? 6 : 4
    height: 8
    visible: control.subMenu
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      id: chevron

      readonly property real near: control.dtk2 ? 1.54 : 0.5
      readonly property real far: control.dtk2 ? 5.07 : 3.5

      strokeColor: control.glyph
      strokeWidth: control.dtk2 ? 1.2 : 1
      fillColor: "transparent"
      capStyle: control.dtk2 ? ShapePath.RoundCap : ShapePath.SquareCap
      startX: control.mirrored ? 6 - near : near
      startY: 0.5
      PathLine {
        x: control.mirrored ? 6 - chevron.far : chevron.far
        y: control.dtk2 ? 4.04 : 4
      }
      PathLine {
        x: control.mirrored ? 6 - chevron.near : chevron.near
        y: control.dtk2 ? 7.57 : 7.5
      }
    }
  }

  background: Item {
    implicitWidth: control.look.minimumWidth
    implicitHeight: 19

    // Made only for an item with an icon: an IconImage looks its name up
    // in every icon theme on disk even when the name is empty, which made
    // each menu slow to build.
    Loader {
      x: control.mirrored ? control.width - control.iconCenter - width / 2
                          : control.iconCenter - width / 2
      y: Math.round((parent.height - height) / 2)
      width: 16
      height: 16
      active: control.hasIcon
      sourceComponent: IconImage {
        name: control.icon.name
        source: control.icon.source
        sourceSize: Qt.size(16, 16)
      }
    }
  }
}
