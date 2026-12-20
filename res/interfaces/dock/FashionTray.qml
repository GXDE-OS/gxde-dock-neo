// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Shapes

// The fashion mode's tray, between two thin splitters: the icons on
// plates, a group of held icons behind a splitter of its own, and the
// arrow button that folds the tray.
//
// Folded, only the held icons stay, right of the button, and an icon that
// asks for attention shows next to them for a while. Dragging an icon
// reorders it, and moves it between the held and the other icons.
Item {
  id: root

  required property DockMetrics metrics

  readonly property bool expanded: TrayHandler.expanded // qmllint disable unqualified
  readonly property int cell: metrics.fashionTrayCell
  readonly property int spacing: metrics.fashionTraySpacing
  // The icon shown by the folded tray because it asks for attention.
  property string attentionService: ""

  // Positions along the tray; an empty group takes no room. A group that
  // folds away, from its full width, takes its gap with it as it narrows,
  // so nothing jumps.
  function gapped(w, full) {
    if (w <= 0)
      return 0
    return w + (full > w ? spacing * w / full : spacing)
  }
  readonly property real normalX: leftSplitter.width + spacing
  readonly property real afterNormal: normalX + gapped(normalClip.width, normalRow.width)
  readonly property real afterSplitter: afterNormal + gapped(holdSplitter.width, 2)
  readonly property real holdX: expanded ? afterSplitter
                                         : afterSplitter + foldButton.width + spacing
  readonly property real controlX: expanded ? afterSplitter + gapped(heldRow.width)
                                            : afterSplitter
  readonly property real attentionX: expanded || heldRow.width === 0
    ? controlX + foldButton.width + spacing
    : holdX + heldRow.width + spacing
  readonly property real rightX: attentionX + gapped(attentionRow.width)

  implicitWidth: Math.round(rightX) + rightSplitter.width
  implicitHeight: metrics.itemHeight
  width: implicitWidth
  height: implicitHeight

  // While folded, one icon asking for attention at a time shows, for 3s
  // at least before another one may take its place.
  function noteAttention(service, attention) {
    if (expanded)
      return
    if (attention) {
      if (attentionHold.running || attentionService === service)
        return
      attentionService = service
    } else if (attentionService === service) {
      attentionService = ""
    } else {
      return
    }
    attentionHold.restart()
  }

  onExpandedChanged: {
    attentionService = ""
    attentionHold.restart()
  }

  Timer {
    id: attentionHold
    interval: 3000
  }

  Rectangle {
    id: leftSplitter
    width: 2
    height: Math.round(parent.height * 0.8)
    anchors.verticalCenter: parent.verticalCenter
    color: Qt.rgba(1, 1, 1, 0.1)
  }

  // The icons that fold away. Folding narrows them into the button.
  Item {
    id: normalClip
    x: root.normalX
    height: parent.height
    clip: true
    width: root.expanded ? normalRow.width : 0

    Behavior on width {
      NumberAnimation {
        duration: root.metrics.fashionTrayFoldDuration
        easing.type: Easing.OutCubic
      }
    }

    Row {
      id: normalRow
      x: Math.round(normalClip.width - width)
      height: parent.height
      spacing: root.spacing

      Repeater {
        model: TrayHandler // qmllint disable unqualified

        delegate: TrayIcon {
          id: icon
          metrics: root.metrics
          y: Math.round((root.height - height) / 2)
          shown: is_visible && !held && service !== root.attentionService
          cellWidth: root.cell
          cellHeight: root.cell
          plate: true
          onNeeds_attentionChanged: root.noteAttention(service, needs_attention)
          onDragStarted: (pos) => root.startDrag(icon, pos)
          onDragMoved: (pos) => root.moveDrag(icon, pos)
          onDragEnded: (pos) => root.endDrag(icon, pos)
        }
      }

      // The dock's own system items, after the apps' icons.
      StatusArea {
        metrics: root.metrics
        plates: true
        group: "normal"
        onCellDragStarted: (cell, pos) => root.startPluginDrag(cell, pos)
        onCellDragMoved: (cell, pos) => root.movePluginDrag(cell, pos)
        onCellDragEnded: (cell, pos) => dragIcon.drop()
      }
    }
  }

  // The splitter before the held icons, which folds away with the tray
  // and beckons while an icon is dragged.
  Item {
    id: holdSplitter
    x: Math.round(root.afterNormal)
    visible: width > 0
    width: root.expanded ? 2 : 0
    height: parent.height
    clip: true

    Behavior on width {
      NumberAnimation {
        duration: root.metrics.fashionTrayFoldDuration
        easing.type: Easing.OutCubic
      }
    }

    Rectangle {
      id: holdLine
      anchors.centerIn: parent
      width: 2
      height: Math.round(holdSplitter.height * 0.3)
      color: "white"
      opacity: 0.1
    }

    SequentialAnimation {
      running: root.metrics.trayDragged !== "" && holdSplitter.visible
      loops: Animation.Infinite
      onRunningChanged: {
        if (!running) {
          holdLine.height = Math.round(holdSplitter.height * 0.3)
          holdLine.opacity = 0.1
        }
      }
      ParallelAnimation {
        NumberAnimation {
          target: holdLine; property: "height"
          to: Math.round(holdSplitter.height * 0.5); duration: 500
        }
        NumberAnimation { target: holdLine; property: "opacity"; to: 0.3; duration: 500 }
      }
      ParallelAnimation {
        NumberAnimation {
          target: holdLine; property: "height"
          to: Math.round(holdSplitter.height * 0.3); duration: 500
        }
        NumberAnimation { target: holdLine; property: "opacity"; to: 0.1; duration: 500 }
      }
    }
  }

  // The held icons.
  Row {
    id: heldRow
    x: Math.round(root.holdX)
    height: parent.height
    spacing: root.spacing

    Repeater {
      model: TrayHandler // qmllint disable unqualified

      delegate: TrayIcon {
        id: heldIcon
        metrics: root.metrics
        y: Math.round((root.height - height) / 2)
        shown: is_visible && held
        cellWidth: root.cell
        cellHeight: root.cell
        plate: true
        onDragStarted: (pos) => root.startDrag(heldIcon, pos)
        onDragMoved: (pos) => root.moveDrag(heldIcon, pos)
        onDragEnded: (pos) => root.endDrag(heldIcon, pos)
      }
    }

    StatusArea {
      metrics: root.metrics
      plates: true
      group: "held"
      onCellDragStarted: (cell, pos) => root.startPluginDrag(cell, pos)
      onCellDragMoved: (cell, pos) => root.movePluginDrag(cell, pos)
      onCellDragEnded: (cell, pos) => dragIcon.drop()
    }
  }

  // The fold button: dark with a light arrow while open, light with a
  // dark arrow while folded.
  Item {
    id: foldButton
    x: Math.round(root.controlX)
    width: root.cell
    height: root.cell
    anchors.verticalCenter: parent.verticalCenter

    Rectangle {
      readonly property real grey: (controlArea.pressed ? 20
                                    : controlArea.containsMouse ? 60 : 40) / 255
      anchors.fill: parent
      radius: 10
      color: root.expanded ? Qt.rgba(grey, grey, grey, 0.5)
                           : Qt.rgba(1, 1, 1, controlArea.pressed ? 0.3
                                          : controlArea.containsMouse ? 0.6 : 0.5)
    }

    // A 9px chevron, pointing where the icons go.
    Shape {
      anchors.centerIn: parent
      width: 9
      height: 9
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeColor: root.expanded ? "white" : "black"
        strokeWidth: 1.2
        fillColor: "transparent"
        startX: root.expanded ? 6 : 3; startY: 1
        PathLine { x: root.expanded ? 2.5 : 6.5; y: 4.5 }
        PathLine { x: root.expanded ? 6 : 3; y: 8 }
      }
    }

    MouseArea {
      id: controlArea
      anchors.fill: parent
      hoverEnabled: true
      onClicked: {
        // Not again while the tray still moves.
        if (debounce.running)
          return
        debounce.start()
        TrayHandler.expanded = !root.expanded // qmllint disable unqualified
      }
    }

    Timer {
      id: debounce
      interval: 400
    }
  }

  Row {
    id: attentionRow
    x: Math.round(root.attentionX)
    height: parent.height

    Repeater {
      model: TrayHandler // qmllint disable unqualified

      delegate: TrayIcon {
        metrics: root.metrics
        y: Math.round((root.height - height) / 2)
        shown: is_visible && service === root.attentionService
        cellWidth: root.cell
        cellHeight: root.cell
        plate: true
        draggable: false
      }
    }
  }

  Rectangle {
    id: rightSplitter
    x: Math.round(root.rightX)
    width: 2
    height: Math.round(parent.height * 0.8)
    anchors.verticalCenter: parent.verticalCenter
    color: Qt.rgba(1, 1, 1, 0.1)
  }

  // Dragging.

  // The icon of the open tray under the global position, or null.
  function iconAt(pos) {
    const rows = expanded ? [normalRow, heldRow] : [heldRow]
    for (const row of rows) {
      for (let i = 0; i < row.children.length; ++i) {
        const icon = row.children[i]
        if (icon.cellWidth === undefined || icon.width <= 0 || icon.dragged)
          continue
        const p = icon.mapFromGlobal(pos.x, pos.y)
        if (p.x >= 0 && p.x < icon.width && p.y >= 0 && p.y < icon.height)
          return icon
      }
    }
    return null
  }

  // Which group a drop at the global position joins: "held", "normal",
  // or "" outside the tray. Open, the icons fold away from the left
  // splitter to the held group's splitter, the held ones from there to
  // the button; folded, the held ones follow the button.
  function groupAt(pos) {
    const p = mapFromGlobal(pos.x, pos.y)
    if (p.y < 0 || p.y >= height)
      return ""
    if (expanded) {
      if (p.x >= leftSplitter.width && p.x < holdSplitter.x)
        return "normal"
      if (p.x >= holdSplitter.x && p.x < foldButton.x)
        return "held"
    } else if (p.x >= foldButton.x + foldButton.width && p.x < attentionX) {
      return "held"
    }
    return ""
  }

  function startDrag(icon, pos) {
    metrics.trayDragged = icon.service
    dragIcon.startImage(Window.window, icon.source, metrics.trayIconSize,
                        root.cell, pos)
  }

  function moveDrag(icon, pos) {
    dragIcon.moveTo(pos)
    const service = icon.service
    const target = iconAt(pos)
    if (target) {
      // Takes the place of the icon under the pointer, in its group.
      TrayHandler.setHeld(service, target.held) // qmllint disable unqualified
      const from = TrayHandler.rowOf(service) // qmllint disable unqualified
      if (from !== target.index)
        TrayHandler.move(from, target.index) // qmllint disable unqualified
    } else {
      const group = groupAt(pos)
      if (group !== "")
        TrayHandler.setHeld(service, group === "held") // qmllint disable unqualified
    }
  }

  // A system item moves between the held and the other items only; it
  // is held as the original dock holds it, in its plugin's settings.
  function startPluginDrag(cell, pos) {
    metrics.trayDragged = "plugin/" + cell.pluginName + "/" + cell.itemKey
    dragIcon.startImage(Window.window, cell.dragSource, metrics.trayIconSize,
                        root.cell, pos)
  }

  function movePluginDrag(cell, pos) {
    dragIcon.moveTo(pos)
    const group = groupAt(pos)
    const key = "holded_" + cell.itemKey
    // qmllint disable unqualified
    if (group !== "" && (PluginSettings.value(cell.pluginName, key, false) === true) !== (group === "held"))
      PluginSettings.setValue(cell.pluginName, key, group === "held")
    // qmllint enable unqualified
  }

  function endDrag(icon, pos) {
    TrayHandler.saveOrder() // qmllint disable unqualified
    dragIcon.drop()
  }

  DragIcon {
    id: dragIcon
    metrics: root.metrics
    onFinished: root.metrics.trayDragged = ""
  }
}
