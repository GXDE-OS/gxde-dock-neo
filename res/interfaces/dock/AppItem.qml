// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Controls.Gxde as Gx

// One app on the dock. Efficient mode marks running and active apps with a
// tinted cell, fashion mode with a bar between the icon and the screen
// edge; the modern look lights them from the screen edge instead.
// Hovering a running app previews its windows; dragging it moves it along
// the dock, or off the dock when dropped well away from it.
Item {
  id: root

  required property DockMetrics metrics
  required property var taskModel

  // Model roles.
  required property int index
  required property string key
  required property string name
  required property string iconName
  required property string title
  required property bool docked
  required property int windowCount
  required property bool active
  required property bool attention
  required property bool launching
  required property var windows
  // One of the app's windows on its own, as "Window Split" shows them.
  required property bool split

  readonly property bool running: windowCount > 0
  readonly property bool dragged: metrics.draggedKey === key
  // Where the icon sits, for the drag to start from and return to.
  readonly property alias iconItem: icon

  // The pointer, in global coordinates, while this app is dragged.
  signal dragStarted(point pos)
  signal dragMoved(point pos)
  signal dragEnded(point pos)

  readonly property bool squeezable: true
  implicitWidth: metrics.cellWidth
  implicitHeight: metrics.cellHeight

  // Efficient mode cell.
  Rectangle {
    id: cell
    visible: !root.metrics.fashion && !root.metrics.modern
             && (root.running || root.active) && !root.dragged
    anchors.fill: parent
    anchors.margins: 1
    color: root.active ? root.metrics.activeFill
         : root.attention ? root.metrics.attentionFill
         : root.metrics.runningFill

    // Along the side on the screen edge.
    Rectangle {
      visible: root.active
      x: root.metrics.position === "right" ? parent.width - width : 0
      y: root.metrics.position === "bottom" ? parent.height - height : 0
      width: root.metrics.vertical ? root.metrics.activeLineWidth : parent.width
      height: root.metrics.vertical ? parent.height : root.metrics.activeLineWidth
      color: root.metrics.accent
    }
  }

  // The modern look's light, in place of both.
  ItemLight {
    visible: root.metrics.modern && !root.dragged
    metrics: root.metrics
    hovered: area.containsMouse
    running: root.running
    active: root.active
    attention: root.attention
  }

  // Fashion mode indicator, 1px off the screen edge.
  RunningIndicator {
    visible: root.metrics.fashion && !root.metrics.modern && root.running && !root.dragged
    active: root.active
    vertical: root.metrics.vertical
    x: !root.metrics.vertical ? Math.round((parent.width - width) / 2)
     : root.metrics.position === "left" ? 1 : parent.width - width - 1
    y: root.metrics.vertical ? Math.round((parent.height - height) / 2)
     : root.metrics.position === "top" ? 1 : parent.height - height - 1
  }

  DockIcon {
    id: icon
    // The dragged icon follows the pointer in a window of its own; its slot
    // stays empty meanwhile.
    visible: !root.dragged
    anchors.centerIn: parent
    size: root.metrics.appIconSize
    source: root.iconName
    hovered: area.containsMouse

    // In fashion mode an app that wants attention swings on, a second apart.
    onSwingFinished: attentionSwing.restart()
  }

  // Starting an app with no windows swings its icon once.
  onLaunchingChanged: {
    if (launching && !running)
      icon.swing()
  }
  // As the original dock, it stands still again once a window shows.
  onWindowCountChanged: {
    if (!attention)
      icon.stopSwing()
  }
  onAttentionChanged: {
    if (attention && metrics.fashion) {
      icon.swing()
    } else if (!attention) {
      attentionSwing.stop()
      icon.stopSwing()
    }
  }

  Timer {
    id: attentionSwing
    interval: 1000
    onTriggered: {
      if (root.attention && root.metrics.fashion)
        icon.swing()
    }
  }

  DockItemArea {
    id: area

    property point pressPos
    property bool dragging: false

    anchors.fill: parent
    metrics: root.metrics
    // Running apps show their windows instead.
    tipText: root.running ? "" : root.name

    onLeftClicked: {
      root.hidePreview()
      root.taskModel.activate(root.index)
    }
    onMiddleClicked: root.taskModel.launch(root.index)
    onRightClicked: {
      root.hidePreview()
      menu.loadActions()
      menu.openBeside(root)
    }
    onHoverHeld: {
      if (root.running)
        root.showPreview()
    }

    onPressed: (mouse) => {
      pressPos = Qt.point(mouse.x, mouse.y)
      root.hidePreview()
    }
    onPositionChanged: (mouse) => {
      const global = mapToGlobal(mouse.x, mouse.y)
      if (dragging) {
        root.dragMoved(global)
        return
      }
      if (!(pressedButtons & Qt.LeftButton))
        return
      const distance = Math.abs(mouse.x - pressPos.x)
                       + Math.abs(mouse.y - pressPos.y)
      // A split window's item stays where its app is, as in the original.
      if (distance > root.metrics.dragThreshold && !root.split) {
        dragging = true
        suppressClick = true
        root.dragStarted(global)
      }
    }
    onReleased: (mouse) => {
      if (!dragging)
        return
      dragging = false
      root.dragEnded(mapToGlobal(mouse.x, mouse.y))
    }
    onCanceled: {
      if (!dragging)
        return
      dragging = false
      root.dragEnded(mapToGlobal(mouseX, mouseY))
    }
  }

  // Turning the wheel on a running app lays out its windows, as the
  // original does; a turn sends many steps, so one request goes per turn.
  property real presentedAt: 0
  WheelHandler {
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: (event) => {
      if (!root.running || Math.abs(event.angleDelta.y) <= 20)
        return
      const now = Date.now()
      if (now - root.presentedAt < 500)
        return
      root.presentedAt = now
      root.hidePreview()
      if (!root.taskModel.presentWindows(root.index))
        root.showPreview()
    }
  }

  // The preview's window is made the first time it shows, as the tip's is.
  property WindowPreview preview: null

  function showPreview() {
    if (!preview)
      preview = previewComponent.createObject(root)
    preview.showPopup()
  }

  function hidePreview() {
    if (preview)
      preview.hidePopup()
  }

  Component {
    id: previewComponent
    WindowPreview {
      metrics: root.metrics
      target: root
      windows: root.windows
      showPictures: root.taskModel.canPreview
      onActivateWindow: (id) => {
        hidePopup()
        root.taskModel.activateWindow(id)
      }
      onCloseWindow: (id) => root.taskModel.closeWindow(id)
    }
  }

  // A preview stays while the pointer is on the item or on the preview, and
  // a moment after, so the pointer can cross the gap between them.
  readonly property bool previewHeld: area.containsMouse || (preview !== null && preview.hovered)
  onPreviewHeldChanged: {
    if (previewHeld)
      previewHideTimer.stop()
    else if (preview && preview.visible)
      previewHideTimer.restart()
  }
  onRunningChanged: if (!running) hidePreview()

  Timer {
    id: previewHideTimer
    interval: root.metrics.previewHideDelay
    onTriggered: root.hidePreview()
  }

  // Files dropped on the app open with it. While they are dragged over a
  // running app its windows show, so they can be dropped on one of them.
  DropArea {
    anchors.fill: parent
    onEntered: (drag) => {
      const isApp = drag.urls.length > 0
                    && root.taskModel.desktopIdOf(drag.urls[0]) !== ""
      drag.accepted = drag.hasUrls && !isApp && drag.source === null
      if (drag.accepted && root.running)
        root.showPreview()
    }
    onDropped: (drop) => {
      const urls = []
      for (const url of drop.urls)
        urls.push(url.toString())
      root.taskModel.openUrls(root.index, urls)
      drop.acceptProposedAction()
    }
  }

  // The original's menu: start or open the app, the actions its desktop
  // file offers, docking, and for a running app its windows.
  DockMenu {
    id: menu

    look: AppMenuLook
    property var actions: []

    // Before openAt, which measures the items to open the menu upwards.
    function loadActions() {
      const actions = root.taskModel.actionsOf(root.index)
      if (JSON.stringify(actions) !== JSON.stringify(menu.actions))
        menu.actions = actions
    }

    onOpened: root.metrics.menuOpen = true
    onClosed: root.metrics.menuOpen = false

    DockMenuItem {
      text: root.running ? qsTr("Open") : qsTr("Launch")
      onTriggered: root.taskModel.launch(root.index)
    }
    Instantiator {
      model: menu.actions
      delegate: DockMenuItem {
        required property var modelData
        text: modelData.name
        onTriggered: root.taskModel.launchAction(root.index, modelData.id)
      }
      onObjectAdded: (index, object) => menu.insertItem(1 + index, object)
      onObjectRemoved: (index, object) => menu.removeItem(object)
    }
    DockMenuItem {
      text: root.docked ? qsTr("Remove from dock") : qsTr("Keep in dock")
      onTriggered: root.taskModel.setDocked(root.index, !root.docked)
    }
    DockMenuItem {
      text: qsTr("All Windows")
      visible: root.running
      height: root.running ? implicitHeight : 0
      onTriggered: {
        if (!root.taskModel.presentWindows(root.index))
          root.showPreview()
      }
    }
    DockMenuItem {
      text: qsTr("Force Quit")
      visible: root.running
      height: root.running ? implicitHeight : 0
      onTriggered: root.taskModel.forceQuit(root.index)
    }
    DockMenuItem {
      text: qsTr("Close All")
      visible: root.running
      height: root.running ? implicitHeight : 0
      onTriggered: root.taskModel.closeAll(root.index)
    }
  }
}
