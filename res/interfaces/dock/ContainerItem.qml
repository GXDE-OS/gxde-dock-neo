// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The efficient mode's container of tray icons put away: an up arrow left
// of the tray while it holds any, opening a popup with those icons on a
// click. While a tray icon is dragged the arrow shows and the popup opens,
// to show where a drop off the dock puts the icon.
Item {
  id: root

  required property DockMetrics metrics
  // A tray icon is being dragged.
  property bool dropping: false

  readonly property int count: TrayHandler.containedCount // qmllint disable unqualified

  // Drags of the icons in the popup, for the tray to handle.
  signal dragStarted(var icon)
  signal systemDragFinished(var icon)

  width: metrics.vertical ? metrics.thickness : metrics.containerWidth
  height: metrics.vertical ? metrics.containerWidth : metrics.itemHeight

  onDroppingChanged: {
    if (dropping)
      popup.showPopup()
    else
      hideTimer.restart()
  }
  onCountChanged: {
    if (count === 0 && !dropping)
      popup.hidePopup()
  }

  // An arrow, 16px, drawn pointing up and turned to point away from the
  // screen edge, where the popup opens.
  Shape {
    visible: root.count > 0 || root.dropping
    anchors.centerIn: parent
    width: 16
    height: 16
    rotation: root.metrics.position === "top" ? 180
            : root.metrics.position === "left" ? 90
            : root.metrics.position === "right" ? -90 : 0
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: "white"
      strokeWidth: 1.2
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      startX: 3.5; startY: 10.5
      PathLine { x: 8; y: 5.5 }
      PathLine { x: 12.5; y: 10.5 }
    }
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    // The right button opens the dock's menu, as on the empty panel.
    acceptedButtons: Qt.LeftButton
    tipText: root.count > 0 ? qsTr("Click to display hidden icon") : ""
    tipEnabled: !popup.visible
    onLeftClicked: {
      if (root.count > 0)
        popup.showPopup()
    }
  }

  // The popup stays while the pointer is on the arrow or in the popup, and
  // a little after, to cross the gap between them.
  readonly property bool popupHeld: area.containsMouse || popup.hovered
                                    || root.dropping
                                    || root.metrics.trayDragged !== ""
                                    // A menu of one of its icons is open.
                                    || (popup.visible && root.metrics.menuOpen)
  onPopupHeldChanged: {
    if (popupHeld)
      hideTimer.stop()
    else
      hideTimer.restart()
  }

  Timer {
    id: hideTimer
    interval: root.metrics.previewHideDelay
    onTriggered: {
      if (!root.popupHeld)
        popup.hidePopup()
    }
  }

  DockPopup {
    id: popup
    metrics: root.metrics
    target: root
    // While an icon is dragged the popup only shows where it goes: the
    // pointer passes through, so it stays with the dock that drags.
    inputTransparent: root.metrics.trayDragged !== ""

    Item {
      // Room for one icon at least, to drop the first one.
      implicitWidth: Math.max(root.metrics.containerCellSize, cells.width)
      implicitHeight: root.metrics.containerCellSize

      Row {
        id: cells
        height: parent.height

        Repeater {
          model: TrayHandler // qmllint disable unqualified

          delegate: TrayIcon {
            id: icon
            metrics: root.metrics
            shown: is_visible && contained
            cellWidth: root.metrics.containerCellSize
            cellHeight: root.metrics.containerCellSize
            // A tip would take the popup's place.
            tipEnabled: false
            systemDrag: true
            // Before the pointer can leave the small popup.
            dragDistance: Qt.styleHints.startDragDistance
            onDragStarted: root.dragStarted(icon)
            onSystemDragFinished: root.systemDragFinished(icon)
          }
        }
      }
    }
  }
}
