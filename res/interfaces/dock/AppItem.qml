// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// One app on the dock. Efficient mode marks running and active apps with a
// tinted cell, fashion mode with a bar under the icon. Hovering a running
// app previews its windows; dragging it moves it along the dock, or off the
// dock when dropped well above it.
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

  readonly property bool running: windowCount > 0
  readonly property bool dragged: metrics.draggedKey === key
  // Where the icon sits, for the drag to start from and return to.
  readonly property alias iconItem: icon

  // The pointer, in global coordinates, while this app is dragged.
  signal dragStarted(point pos)
  signal dragMoved(point pos)
  signal dragEnded(point pos)

  implicitWidth: metrics.itemWidth
  implicitHeight: metrics.itemHeight

  // Efficient mode cell.
  Rectangle {
    id: cell
    visible: !root.metrics.fashion && (root.running || root.active)
             && !root.dragged
    anchors.fill: parent
    anchors.margins: 1
    color: root.active ? root.metrics.activeFill
         : root.attention ? root.metrics.attentionFill
         : root.metrics.runningFill

    Rectangle {
      visible: root.active
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: root.metrics.activeLineWidth
      color: root.metrics.accent
    }
  }

  // Fashion mode indicator.
  RunningIndicator {
    visible: root.metrics.fashion && root.running && !root.dragged
    active: root.active
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 1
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
      preview.hidePopup()
      root.taskModel.activate(root.index)
    }
    onMiddleClicked: root.taskModel.launch(root.index)
    onRightClicked: {
      preview.hidePopup()
      menu.openAt(area, area.mouseX, area.mouseY)
    }
    onHoverHeld: {
      if (root.running)
        preview.showPopup()
    }

    onPressed: (mouse) => {
      pressPos = Qt.point(mouse.x, mouse.y)
      preview.hidePopup()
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
      if (distance > root.metrics.dragThreshold) {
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

  WindowPreview {
    id: preview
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

  // A preview stays while the pointer is on the item or on the preview, and
  // a moment after, so the pointer can cross the gap between them.
  readonly property bool previewHeld: area.containsMouse || preview.hovered
  onPreviewHeldChanged: {
    if (previewHeld)
      previewHideTimer.stop()
    else if (preview.visible)
      previewHideTimer.restart()
  }
  onRunningChanged: if (!running) preview.hidePopup()

  Timer {
    id: previewHideTimer
    interval: root.metrics.previewHideDelay
    onTriggered: preview.hidePopup()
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
        preview.showPopup()
    }
    onDropped: (drop) => {
      const urls = []
      for (const url of drop.urls)
        urls.push(url.toString())
      root.taskModel.openUrls(root.index, urls)
      drop.acceptProposedAction()
    }
  }

  DockMenu {
    id: menu
    onOpened: root.metrics.menuOpen = true
    onClosed: root.metrics.menuOpen = false

    DockMenuItem {
      text: root.running ? qsTr("Open new window") : qsTr("Open")
      onTriggered: root.taskModel.launch(root.index)
    }
    DockMenuSeparator {}
    DockMenuItem {
      text: root.docked ? qsTr("Undock") : qsTr("Dock")
      onTriggered: root.taskModel.setDocked(root.index, !root.docked)
    }
    DockMenuItem {
      text: qsTr("Close All")
      visible: root.running
      height: root.running ? implicitHeight : 0
      onTriggered: root.taskModel.closeAll(root.index)
    }
  }
}
