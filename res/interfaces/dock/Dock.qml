// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// The dock window. Efficient mode spans the screen: launcher and apps on the
// left, tray and clock on the right. Fashion mode is a centred panel with
// rounded top corners that holds everything in one row.
Window {
  id: root

  // DockWindow.place() shows the window once it knows its size.
  visible: false
  color: "transparent"
  title: "gxde-dock"

  DockMetrics {
    id: dockMetrics
    // qmllint disable unqualified
    fashion: DockSettings.fashionMode
    iconSize: DockSettings.iconSize
    opacity: DockSettings.opacity
    // qmllint enable unqualified
  }

  readonly property rect screenGeometry: DockWindow.screenGeometry // qmllint disable unqualified
  readonly property int panelHeight: dockMetrics.itemHeight
  // The fashion panel changes width as apps come and go and the tray folds,
  // inside a window as wide as it may get: resizing and moving the window
  // itself on every step of a fold would shake the dock.
  readonly property int windowWidth: dockMetrics.fashion
    ? screenGeometry.width - 2 * dockMetrics.fashionScreenPadding
    : screenGeometry.width
  readonly property int panelWidth: dockMetrics.fashion
    ? Math.min(Math.ceil(fashionRow.implicitWidth) + 2 * dockMetrics.panelMargin,
               windowWidth)
    : windowWidth
  // Whole pixels, so the icons do not blur or wobble while it changes.
  readonly property int panelX: Math.round((windowWidth - panelWidth) / 2)

  onWindowWidthChanged: placeTimer.restart()
  onPanelHeightChanged: placeTimer.restart()
  // Width and place change together, and either handler may run before
  // the other value follows: update once both have.
  onPanelWidthChanged: Qt.callLater(updatePanel)
  onPanelXChanged: Qt.callLater(updatePanel)
  Component.onCompleted: {
    DockWindow.attach(root) // qmllint disable unqualified
    placeTimer.restart()
  }

  // Coalesces the size changes of one model update into one resize.
  Timer {
    id: placeTimer
    interval: 0
    onTriggered: {
      if (root.panelWidth <= 0)
        return
      DockWindow.place(root.windowWidth, root.panelHeight) // qmllint disable unqualified
      root.updatePanel()
    }
  }

  // The plugins the menu turns on and off, in the original's order: by
  // name, backwards. Some show only when what they start is installed, as
  // the original lists only the plugins installed.
  readonly property var switchablePlugins: [
    { name: "trash", title: qsTr("Trash"), shown: dockMetrics.fashion },
    { name: "system-monitor", title: qsTr("System Monitor"),
      shown: DockActions.hasProgram("deepin-system-monitor-plugin-popup") }, // qmllint disable unqualified
    { name: "sys_monitor", title: qsTr("Monitor"), shown: true },
    { name: "shutdown", title: qsTr("Power"), shown: true },
    { name: "permission-monitor", title: qsTr("Permission Monitor"), shown: true },
    { name: "onboard", title: qsTr("Virtual Keyboard"),
      shown: DockActions.hasProgram("onboard") }, // qmllint disable unqualified
    { name: "notify", title: qsTr("Notify"), shown: true },
    { name: "grand-search", title: qsTr("Grand Search"),
      shown: DockActions.hasProgram("dde-grand-search") }, // qmllint disable unqualified
    { name: "datetime", title: qsTr("Datetime"), shown: true },
  ]

  // The figures and the device use are followed only while a plugin
  // shows them.
  Binding {
    target: SystemStats // qmllint disable unqualified
    property: "active"
    value: dockMetrics.pluginOn("sys_monitor") || dockMetrics.pluginOn("system-monitor")
  }
  Binding {
    target: DeviceUsage // qmllint disable unqualified
    property: "active"
    value: dockMetrics.pluginOn("permission-monitor")
  }

  // Input, and the blur behind, only where the panel is.
  function updatePanel() {
    if (windowWidth <= 0)
      return
    const panel = Qt.rect(panelX, 0, panelWidth, panelHeight)
    DockWindow.setPanelRect(panel) // qmllint disable unqualified
    if (Gx.WindowEffects.isBlurSupported())
      Gx.WindowEffects.setBlurBehind(root, panel,
                                     dockMetrics.fashion ? dockMetrics.fashionRadius : 0)
  }

  // Panel background. The fashion panel rounds only its top corners.
  // One shape: the colour is see-through, and a second shape over the bottom
  // corners would darken where the two overlap.
  Rectangle {
    x: root.panelX
    width: root.panelWidth
    height: parent.height
    topLeftRadius: dockMetrics.fashion ? dockMetrics.fashionRadius : 0
    topRightRadius: topLeftRadius
    bottomLeftRadius: 0
    bottomRightRadius: 0
    color: dockMetrics.panelColor
  }

  // Right click on the empty panel.
  MouseArea {
    id: panelArea
    x: root.panelX
    width: root.panelWidth
    height: parent.height
    acceptedButtons: Qt.RightButton
    onClicked: (mouse) => dockMenu.openAt(panelArea, mouse.x, mouse.y)

    DockMenu {
      id: dockMenu
      onOpened: dockMetrics.menuOpen = true
      onClosed: dockMetrics.menuOpen = false

      DockMenu {
        title: qsTr("Mode")
        ChoiceMenuItem {
          text: qsTr("Fashion Mode")
          selected: dockMetrics.fashion
          onTriggered: DockSettings.fashionMode = true // qmllint disable unqualified
        }
        ChoiceMenuItem {
          text: qsTr("Efficient Mode")
          selected: !dockMetrics.fashion
          onTriggered: DockSettings.fashionMode = false // qmllint disable unqualified
        }
      }

      DockMenu {
        title: qsTr("Size")
        // The three sizes of the original dock.
        ChoiceMenuItem {
          text: qsTr("Large")
          selected: dockMetrics.iconSize === 48
          onTriggered: DockSettings.iconSize = 48 // qmllint disable unqualified
        }
        ChoiceMenuItem {
          text: qsTr("Medium")
          selected: dockMetrics.iconSize === 36
          onTriggered: DockSettings.iconSize = 36 // qmllint disable unqualified
        }
        ChoiceMenuItem {
          text: qsTr("Small")
          selected: dockMetrics.iconSize === 30
          onTriggered: DockSettings.iconSize = 30 // qmllint disable unqualified
        }
      }

      DockMenu {
        title: qsTr("Plugins")
        Repeater {
          model: root.switchablePlugins.filter((plugin) => plugin.shown)
          ChoiceMenuItem {
            required property var modelData
            text: modelData.title
            selected: dockMetrics.pluginOn(modelData.name)
            onTriggered: dockMetrics.setPluginOn(modelData.name, !selected)
          }
        }
      }
    }
  }

  Component {
    id: appDelegate
    AppItem {
      id: app
      metrics: dockMetrics
      taskModel: TaskModel // qmllint disable unqualified
      onDragStarted: (pos) => root.startDrag(app, pos)
      onDragMoved: (pos) => root.moveDrag(app, pos)
      onDragEnded: (pos) => root.endDrag(app, pos)
    }
  }

  // The app items of the current mode.
  readonly property Repeater apps: dockMetrics.fashion ? fashionApps : efficientApps

  // The row of the app item under the global x, or -1.
  function appRowAt(globalX) {
    for (let row = 0; row < apps.count; ++row) {
      const item = apps.itemAt(row)
      if (!item)
        continue
      const left = item.mapToGlobal(0, 0).x
      if (globalX >= left && globalX < left + item.width)
        return row
    }
    return -1
  }

  // How many docked apps lie left of the global x: where a new one goes.
  function dockedRowAt(globalX) {
    let row = 0
    for (let i = 0; i < apps.count; ++i) {
      const item = apps.itemAt(i)
      if (!item || !item.docked)
        continue
      if (item.mapToGlobal(item.width / 2, 0).x < globalX)
        ++row
    }
    return row
  }

  function startDrag(app, pos) {
    dockMetrics.draggedKey = app.key
    dragIcon.start(root, app.iconName, app.iconItem.size, pos)
  }

  function moveDrag(app, pos) {
    dragIcon.moveTo(pos)
    dragIcon.removable = app.docked
        && pos.y < root.y - dockMetrics.dragRemoveDistance * root.height
    // Over the dock the app trades places with the one under the pointer.
    if (pos.y < root.y || pos.y >= root.y + root.height)
      return
    const row = appRowAt(pos.x)
    if (row >= 0 && row !== app.index
        && TaskModel.canMove(app.index, row)) // qmllint disable unqualified
      TaskModel.move(app.index, row) // qmllint disable unqualified
  }

  function endDrag(app, pos) {
    if (dragIcon.removable) {
      // Undocking rebuilds the row, which would stall the first frames of
      // the animation: undock once it is over.
      dragIcon.undockKey = app.key
      dragIcon.vanish()
      return
    }
    TaskModel.saveOrder() // qmllint disable unqualified
    dragIcon.returnTo(app.iconItem.mapToGlobal(0, 0))
  }

  DragIcon {
    id: dragIcon

    property string undockKey

    metrics: dockMetrics
    onFinished: {
      if (undockKey !== "") {
        TaskModel.setDocked(TaskModel.rowOf(undockKey), false) // qmllint disable unqualified
        undockKey = ""
      }
      dockMetrics.draggedKey = ""
    }
  }

  // Apps dragged in from the launcher or a file manager are docked where
  // they are dropped.
  DropArea {
    anchors.fill: parent

    function desktopIdOf(drag) {
      const candidates = []
      if (drag.formats.indexOf("RequestDock") >= 0)
        candidates.push(drag.getDataAsString("RequestDock"))
      if (drag.hasText)
        candidates.push(drag.text)
      for (const url of drag.urls)
        candidates.push(url.toString())
      for (const candidate of candidates) {
        const id = TaskModel.desktopIdOf(candidate) // qmllint disable unqualified
        if (id !== "")
          return id
      }
      return ""
    }

    // A tray icon of the efficient mode dragged.
    readonly property string trayFormat: "application/x-gxde-dock-tray"
    function isTray(drag) {
      return !dockMetrics.fashion && drag.formats.indexOf(trayFormat) >= 0
    }

    onEntered: (drag) => {
      drag.accepted = isTray(drag)
          || (drag.source === null && desktopIdOf(drag) !== "")
    }
    onPositionChanged: (drag) => {
      if (isTray(drag))
        efficientTray.dragMoved(mapToGlobal(drag.x, drag.y))
    }
    onExited: efficientTray.dragOver = false
    onDropped: (drop) => {
      if (isTray(drop)) {
        efficientTray.dropped(mapToGlobal(drop.x, drop.y))
        drop.acceptProposedAction()
        return
      }
      const id = desktopIdOf(drop)
      if (id === "")
        return
      const pos = mapToGlobal(drop.x, drop.y)
      TaskModel.dockAt(id, root.dockedRowAt(pos.x)) // qmllint disable unqualified
      drop.acceptProposedAction()
    }
  }

  // Efficient mode.
  Row {
    visible: !dockMetrics.fashion
    anchors.left: parent.left
    anchors.leftMargin: dockMetrics.panelMargin
    height: parent.height

    LauncherItem { metrics: dockMetrics }
    Repeater {
      id: efficientApps
      model: dockMetrics.fashion ? null : TaskModel // qmllint disable unqualified
      delegate: appDelegate
    }
  }

  Row {
    visible: !dockMetrics.fashion
    anchors.right: parent.right
    height: parent.height

    TrayArea {
      id: efficientTray
      metrics: dockMetrics
    }
    StatusArea { metrics: dockMetrics }
    PluginArea { metrics: dockMetrics }
    DateTimeItem {
      visible: dockMetrics.pluginOn("datetime")
      metrics: dockMetrics
    }
    ShowDesktopItem {
      metrics: dockMetrics
      height: parent.height
    }
  }

  // Fashion mode.
  Row {
    id: fashionRow
    visible: dockMetrics.fashion
    x: root.panelX + Math.round((root.panelWidth - implicitWidth) / 2)
    height: parent.height

    LauncherItem { metrics: dockMetrics }
    Repeater {
      id: fashionApps
      model: dockMetrics.fashion ? TaskModel : null // qmllint disable unqualified
      delegate: appDelegate
    }
    FashionTray { metrics: dockMetrics }
    DateTimeItem {
      visible: dockMetrics.pluginOn("datetime")
      metrics: dockMetrics
    }
    PluginArea { metrics: dockMetrics }
    TrashItem {
      visible: dockMetrics.pluginOn("trash")
      metrics: dockMetrics
    }
  }
}
