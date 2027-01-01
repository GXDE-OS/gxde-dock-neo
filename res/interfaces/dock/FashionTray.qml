// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The fashion mode's tray, between two thin splitters: the icons on
// plates, a group of held icons behind a splitter of its own, and the
// arrow button that folds the tray.
//
// Folded, only the held icons stay, after the button, and next to them the
// last icon that appeared, changed its picture or asked for attention,
// until it is clicked. Dragging an icon reorders it, and moves it between
// the held and the other icons.
//
// Positions are worked out along the dock: left to right above or below
// the screen, top to bottom beside it.
Item {
  id: root

  required property DockMetrics metrics

  readonly property bool expanded: TrayHandler.expanded // qmllint disable unqualified
  readonly property bool vertical: metrics.vertical
  // The size of an item along the dock.
  function length(item) {
    return vertical ? item.height : item.width
  }
  readonly property int cell: metrics.fashionTrayCell
  readonly property int spacing: metrics.fashionTraySpacing
  // The icon the folded tray keeps out because it has news.
  property string attentionService: ""

  // Positions along the tray; an empty group takes no room. A group that
  // folds away, from its full width, takes its gap with it as it narrows,
  // so nothing jumps.
  function gapped(w, full) {
    if (w <= 0)
      return 0
    return w + (full > w ? spacing * w / full : spacing)
  }
  readonly property real normalX: 2 + spacing
  readonly property real afterNormal: normalX + gapped(normalClip.length, length(normalRow))
  readonly property real afterSplitter: afterNormal + gapped(holdSplitter.length, 2)
  readonly property real holdX: expanded ? afterSplitter
                                         : afterSplitter + cell + spacing
  readonly property real controlX: expanded ? afterSplitter + gapped(length(heldRow))
                                            : afterSplitter
  readonly property real attentionX: expanded || length(heldRow) === 0
    ? controlX + cell + spacing
    : holdX + length(heldRow) + spacing
  readonly property real rightX: attentionX + gapped(length(attentionRow))
  readonly property int trayLength: Math.round(rightX) + 2

  implicitWidth: vertical ? metrics.thickness : trayLength
  implicitHeight: vertical ? trayLength : metrics.itemHeight
  width: implicitWidth
  height: implicitHeight

  // Where a child goes across the tray, to be centred.
  function acrossCentre(item) {
    return Math.round(((vertical ? width : height) - (vertical ? item.width : item.height)) / 2)
  }

  // While folded, one icon with news shows at a time, for 3s at least
  // before another one may take its place.
  function noteNews(icon) {
    if (expanded || !icon.is_visible || icon.held || attentionHold.running
        || attentionService === icon.service)
      return
    attentionService = icon.service
    attentionHold.restart()
  }

  // Clicked, the icon folds away again.
  function dropNews(service) {
    if (attentionService !== service)
      return
    attentionService = ""
    attentionHold.restart()
  }

  onExpandedChanged: {
    attentionService = ""
    attentionHold.restart()
  }

  // Runs from the start: the icons already there are no news.
  Timer {
    id: attentionHold
    interval: 3000
    running: true
  }

  Rectangle {
    id: leftSplitter
    width: root.vertical ? Math.round(parent.width * 0.8) : 2
    height: root.vertical ? 2 : Math.round(parent.height * 0.8)
    x: root.vertical ? root.acrossCentre(this) : 0
    y: root.vertical ? 0 : root.acrossCentre(this)
    color: Qt.rgba(1, 1, 1, 0.1)
  }

  // The icons that fold away. Folding narrows them into the button.
  Item {
    id: normalClip
    property real length: root.expanded ? root.length(normalRow) : 0
    x: root.vertical ? 0 : root.normalX
    y: root.vertical ? root.normalX : 0
    width: root.vertical ? parent.width : length
    height: root.vertical ? length : parent.height
    clip: true

    Behavior on length {
      NumberAnimation {
        duration: root.metrics.fashionTrayFoldDuration
        easing.type: Easing.OutCubic
      }
    }

    DockLine {
      id: normalRow
      vertical: root.vertical
      // Folding slides the icons towards the button.
      x: root.vertical ? root.acrossCentre(this) : Math.round(normalClip.width - width)
      y: root.vertical ? Math.round(normalClip.height - height) : root.acrossCentre(this)
      spacing: root.spacing

      Repeater {
        model: TrayHandler // qmllint disable unqualified

        delegate: TrayIcon {
          id: icon
          metrics: root.metrics
          shown: is_visible && !held && service !== root.attentionService
          cellWidth: root.cell
          cellHeight: root.cell
          plate: true
          Component.onCompleted: root.noteNews(icon)
          onIs_visibleChanged: root.noteNews(icon)
          onIcon_revisionChanged: root.noteNews(icon)
          onNeeds_attentionChanged: {
            if (needs_attention)
              root.noteNews(icon)
          }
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
    property real length: root.expanded ? 2 : 0
    // Across the tray.
    readonly property real span: root.vertical ? width : height
    x: root.vertical ? 0 : Math.round(root.afterNormal)
    y: root.vertical ? Math.round(root.afterNormal) : 0
    visible: length > 0
    width: root.vertical ? parent.width : length
    height: root.vertical ? length : parent.height
    clip: true

    Behavior on length {
      NumberAnimation {
        duration: root.metrics.fashionTrayFoldDuration
        easing.type: Easing.OutCubic
      }
    }

    Rectangle {
      id: holdLine
      // How far it reaches across the tray, as a share of it.
      property real reach: 0.3
      anchors.centerIn: parent
      width: root.vertical ? Math.round(holdSplitter.span * reach) : 2
      height: root.vertical ? 2 : Math.round(holdSplitter.span * reach)
      color: "white"
      opacity: 0.1
    }

    SequentialAnimation {
      running: root.metrics.trayDragged !== "" && holdSplitter.visible
      loops: Animation.Infinite
      onRunningChanged: {
        if (!running) {
          holdLine.reach = 0.3
          holdLine.opacity = 0.1
        }
      }
      ParallelAnimation {
        NumberAnimation { target: holdLine; property: "reach"; to: 0.5; duration: 500 }
        NumberAnimation { target: holdLine; property: "opacity"; to: 0.3; duration: 500 }
      }
      ParallelAnimation {
        NumberAnimation { target: holdLine; property: "reach"; to: 0.3; duration: 500 }
        NumberAnimation { target: holdLine; property: "opacity"; to: 0.1; duration: 500 }
      }
    }
  }

  // The held icons.
  DockLine {
    id: heldRow
    vertical: root.vertical
    x: root.vertical ? root.acrossCentre(this) : Math.round(root.holdX)
    y: root.vertical ? Math.round(root.holdX) : root.acrossCentre(this)
    spacing: root.spacing

    Repeater {
      model: TrayHandler // qmllint disable unqualified

      delegate: TrayIcon {
        id: heldIcon
        metrics: root.metrics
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
    x: root.vertical ? root.acrossCentre(this) : Math.round(root.controlX)
    y: root.vertical ? Math.round(root.controlX) : root.acrossCentre(this)
    width: root.cell
    height: root.cell

    Rectangle {
      readonly property real grey: (controlArea.pressed ? 20
                                    : controlArea.containsMouse ? 60 : 40) / 255
      anchors.fill: parent
      radius: 10
      color: root.expanded ? Qt.rgba(grey, grey, grey, 0.5)
                           : Qt.rgba(1, 1, 1, controlArea.pressed ? 0.3
                                          : controlArea.containsMouse ? 0.6 : 0.5)
    }

    // A 9px chevron, pointing where the icons go: drawn for a row, turned
    // for a column.
    Shape {
      anchors.centerIn: parent
      width: 9
      height: 9
      rotation: root.vertical ? 90 : 0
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

  DockLine {
    id: attentionRow
    vertical: root.vertical
    x: root.vertical ? root.acrossCentre(this) : Math.round(root.attentionX)
    y: root.vertical ? Math.round(root.attentionX) : root.acrossCentre(this)

    Repeater {
      model: TrayHandler // qmllint disable unqualified

      delegate: TrayIcon {
        metrics: root.metrics
        shown: is_visible && !held && service === root.attentionService
        cellWidth: root.cell
        cellHeight: root.cell
        plate: true
        draggable: false
        onUsed: root.dropNews(service)
      }
    }
  }

  Rectangle {
    id: rightSplitter
    width: root.vertical ? Math.round(parent.width * 0.8) : 2
    height: root.vertical ? 2 : Math.round(parent.height * 0.8)
    x: root.vertical ? root.acrossCentre(this) : Math.round(root.rightX)
    y: root.vertical ? Math.round(root.rightX) : root.acrossCentre(this)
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
  // or "" outside the tray. Open, the icons fold away from the first
  // splitter to the held group's splitter, the held ones from there to
  // the button; folded, the held ones follow the button.
  function groupAt(pos) {
    const p = mapFromGlobal(pos.x, pos.y)
    const along = vertical ? p.y : p.x
    const across = vertical ? p.x : p.y
    if (across < 0 || across >= (vertical ? width : height))
      return ""
    if (expanded) {
      if (along >= 2 && along < afterNormal)
        return "normal"
      if (along >= afterNormal && along < controlX)
        return "held"
    } else if (along >= controlX + cell && along < attentionX) {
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
