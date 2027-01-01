// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Controls.Gxde as Gx

// The dock window, along one edge of the screen. Efficient mode spans the
// edge: launcher and apps at its start, tray and clock at its end. Fashion
// mode is a centred panel, rounded on the side away from the edge, that
// holds everything in one line. A dock that hides slides off the edge and
// comes back when the pointer reaches it.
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
    modern: DockSettings.modern
    composited: DockWindow.composited
    iconSize: DockSettings.iconSize
    opacity: DockSettings.opacity
    position: DockSettings.position
    // qmllint enable unqualified
    squeeze: root.fashionSqueeze
  }

  readonly property string edge: dockMetrics.position
  readonly property bool vertical: dockMetrics.vertical
  readonly property rect screenGeometry: DockWindow.screenGeometry // qmllint disable unqualified
  // Sizes along the edge and across it, whichever edge it is.
  readonly property int panelThickness: dockMetrics.thickness
  // The window spans the edge in both modes, and the panel is drawn in it:
  // the fashion panel changes length as apps come and go and the tray
  // folds, and resizing and moving the window itself on every step of a
  // fold would shake the dock.
  readonly property int windowLength: vertical ? screenGeometry.height : screenGeometry.width
  readonly property int fashionLength: vertical ? fashionRow.implicitHeight
                                                : fashionRow.implicitWidth

  function measureCells(line) {
    let cells = 0
    let fixed = 0
    for (const child of line.children) {
      if (!child.visible)
        continue
      if (child.squeezable === true) {
        ++cells
      } else if (child.holdsCells === true) {
        const inner = measureCells(child)
        cells += inner.cells
        fixed += inner.fixed
      } else {
        fixed += vertical ? child.implicitHeight : child.implicitWidth
      }
    }
    return { cells: cells, fixed: fixed }
  }

  readonly property int fashionSqueeze: {
    if (!dockMetrics.fashion)
      return 0
    const measured = measureCells(fashionRow)
    if (measured.cells === 0)
      return 0
    const full = vertical ? dockMetrics.itemHeight : dockMetrics.itemWidth
    const room = windowLength - 2 * dockMetrics.fashionScreenPadding
                 - 2 * dockMetrics.panelMargin
    const over = measured.cells * full + measured.fixed - room
    return over > 0 ? Math.min(full - 1, Math.ceil(over / measured.cells)) : 0
  }

  readonly property int panelLength: dockMetrics.fashion
    ? Math.min(Math.ceil(fashionLength) + 2 * dockMetrics.panelMargin,
               windowLength - 2 * dockMetrics.fashionScreenPadding)
    : windowLength
  // Whole pixels, so the icons do not blur or wobble while it changes.
  readonly property int panelStart: Math.round((windowLength - panelLength) / 2)

  // A change of mode or size morphs the panel from where it was to where it
  // goes, as the original animates its window; the items take their new
  // places at once and show through it. `morph` runs from 0 to 1, eased.
  property real morph: 1
  readonly property bool morphing: morph < 1
  // The panel before the change: the last place it settled in.
  property real fromStart: 0
  property real fromLength: 0
  property real fromThickness: 0
  property real settledStart: 0
  property real settledLength: 0
  property real settledThickness: 0
  readonly property real shownStart: morphing
    ? fromStart + (panelStart - fromStart) * morph : panelStart
  readonly property real shownLength: morphing
    ? fromLength + (panelLength - fromLength) * morph : panelLength
  readonly property real shownThickness: morphing
    ? fromThickness + (panelThickness - fromThickness) * morph : panelThickness
  // The corners away from the screen edge, which change with the mode.
  property real shownRadius: dockMetrics.panelRadius
  Behavior on shownRadius {
    NumberAnimation { duration: 300; easing.type: Easing.InOutCubic }
  }
  // The shadow, on the panel's side away from the screen edge. Only where
  // what the window leaves transparent shows the desktop: X11 without a
  // compositing manager would paint it black.
  readonly property int shadow: dockMetrics.composited ? dockMetrics.shadowSize : 0
  // Thick enough for both panels while it morphs, and their shadow.
  readonly property int windowThickness: shadow + (morphing
    ? Math.max(Math.ceil(fromThickness), panelThickness) : panelThickness)

  function startMorph() {
    // Nothing settled yet: the dock is only starting.
    if (settledLength <= 0)
      return
    fromStart = settledStart
    fromLength = settledLength
    fromThickness = settledThickness
    morph = 0
    morphAnimation.restart()
  }

  // Settles after the bindings of one change have all followed, so that a
  // change of mode still finds the panel as it was.
  function settle() {
    if (morphing)
      return
    settledStart = panelStart
    settledLength = panelLength
    settledThickness = panelThickness
  }

  NumberAnimation {
    id: morphAnimation
    target: root
    property: "morph"
    from: 0
    to: 1
    duration: 300
    easing.type: Easing.InOutCubic
    onFinished: root.settle()
  }

  Connections {
    target: dockMetrics
    function onFashionChanged() { root.startMorph() }
    function onIconSizeChanged() { root.startMorph() }
    function onModernChanged() { root.startMorph() }
  }

  // On another edge the dock comes in afresh: nothing morphs from the old
  // edge, and it slides in from the new one.
  onEdgeChanged: {
    morphAnimation.stop()
    morph = 1
    settledLength = 0
    Qt.callLater(settle)
    hideProgress = 1
    slideTo(hidden ? 1 : 0)
  }

  // Hiding. "Keep Hidden" hides the dock whenever nothing holds it;
  // "Smart Hide" when the dock daemon says a window is in its way, as the
  // original. The pointer at the screen edge brings it back.
  readonly property string hideMode: DockSettings.hideMode // qmllint disable unqualified
  readonly property bool wantsHidden: hideMode === "keep-hidden"
    || (hideMode === "smart-hide" && SmartHide.hide) // qmllint disable unqualified
  // What keeps the dock shown: the pointer on it, one of its menus or
  // popups, a drag.
  readonly property bool held: dockHover.hovered || dockMetrics.menuOpen
    || dockMetrics.dragging || dockMetrics.openPopup !== null
    || stageDrop.containsDrag || edgeDrop.containsDrag
  property bool hidden: false
  // 0 shown, 1 hidden.
  property real hideProgress: 0
  // Hidden, the shadow leaves the screen too.
  readonly property real slide: hideProgress * (shownThickness + shadow)

  function updateHidden() {
    const hide = wantsHidden && !held
    if (hide === hidden) {
      hideTimer.stop()
      return
    }
    // As the original, it shows a moment after the pointer reaches it and
    // hides a moment after it leaves; otherwise at once.
    hideTimer.interval = hide ? dockMetrics.hideDelay
                              : dockHover.hovered ? dockMetrics.showDelay : 0
    hideTimer.restart()
  }
  onWantsHiddenChanged: updateHidden()
  onHeldChanged: updateHidden()
  onHiddenChanged: slideTo(hidden ? 1 : 0)
  onHideModeChanged: placeTimer.restart()

  Timer {
    id: hideTimer
    onTriggered: root.hidden = root.wantsHidden && !root.held
  }

  function slideTo(progress) {
    slideAnimation.stop()
    slideAnimation.from = hideProgress
    slideAnimation.to = progress
    slideAnimation.start()
  }

  NumberAnimation {
    id: slideAnimation
    target: root
    property: "hideProgress"
    duration: 300
    easing.type: Easing.InOutCubic
  }

  // The daemon decides "Smart Hide" from where the shown dock is.
  Binding {
    target: SmartHide // qmllint disable unqualified
    property: "active"
    value: root.hideMode === "smart-hide"
  }
  function reportRect() {
    if (hideMode !== "smart-hide" || settledLength <= 0)
      return
    const panel = panelRect(settledStart, settledLength, settledThickness, 0)
    SmartHide.setDockRect(Qt.rect(root.x + panel.x, root.y + panel.y, // qmllint disable unqualified
                                  panel.width, panel.height),
                          Screen.devicePixelRatio)
  }
  onSettledStartChanged: Qt.callLater(reportRect)
  onSettledLengthChanged: Qt.callLater(reportRect)
  onSettledThicknessChanged: Qt.callLater(reportRect)
  onXChanged: Qt.callLater(reportRect)
  onYChanged: Qt.callLater(reportRect)

  onWindowLengthChanged: placeTimer.restart()
  onWindowThicknessChanged: placeTimer.restart()
  onPanelStartChanged: Qt.callLater(settle)
  onPanelLengthChanged: Qt.callLater(settle)
  onPanelThicknessChanged: Qt.callLater(settle)
  onShownRadiusChanged: Qt.callLater(updatePanel)
  // Length and place change together, and either handler may run before
  // the other value follows: update once both have.
  onShownStartChanged: Qt.callLater(updatePanel)
  onShownLengthChanged: Qt.callLater(updatePanel)
  onShownThicknessChanged: Qt.callLater(updatePanel)
  onSlideChanged: Qt.callLater(updatePanel)
  onWidthChanged: Qt.callLater(updatePanel)
  onHeightChanged: Qt.callLater(updatePanel)
  Component.onCompleted: {
    DockWindow.attach(root) // qmllint disable unqualified
    hidden = wantsHidden
    hideProgress = hidden ? 1 : 0
    placeTimer.restart()
  }

  // Coalesces the size changes of one model update into one resize.
  Timer {
    id: placeTimer
    interval: 0
    onTriggered: {
      if (root.panelLength <= 0)
        return
      // qmllint disable unqualified
      DockWindow.position = root.edge
      DockWindow.reserve = root.hideMode === "keep-showing"
      DockWindow.shadow = root.shadow
      DockWindow.place(root.vertical ? root.windowThickness : root.windowLength,
                       root.vertical ? root.windowLength : root.windowThickness)
      // qmllint enable unqualified
      root.updatePanel()
      root.reportRect()
    }
  }

  // The plugins the menu turns on and off, in the original's order: by
  // name, backwards. Some are listed only when what they start is
  // installed, as the original lists only the plugins installed, and the
  // trash only in fashion mode. Whether a program is installed is looked up
  // once, and the trash is hidden rather than left out, so a change of mode
  // does not rebuild the list.
  readonly property var switchablePlugins: {
    const has = (program) => DockActions.hasProgram(program) // qmllint disable unqualified
    return [
      { name: "trash", title: qsTr("Trash"), installed: true },
      { name: "system-monitor", title: qsTr("System Monitor"),
        installed: has("deepin-system-monitor-plugin-popup") },
      { name: "sys_monitor", title: qsTr("Monitor"), installed: true },
      { name: "shutdown", title: qsTr("Power"), installed: true },
      { name: "permission-monitor", title: qsTr("Permission Monitor"), installed: true },
      { name: "onboard", title: qsTr("Virtual Keyboard"), installed: has("onboard") || has("kylin-virtual-keyboard") },
      { name: "notify", title: qsTr("Notify"), installed: true },
      { name: "grand-search", title: qsTr("Grand Search"), installed: has("dde-grand-search") },
      { name: "datetime", title: qsTr("Datetime"), installed: true },
    ].filter((plugin) => plugin.installed)
  }

  // The efficient mode's tray icons are dragged by the system.
  Binding {
    target: DockWindow // qmllint disable unqualified
    property: "systemDrag"
    value: !dockMetrics.fashion && dockMetrics.trayDragged !== ""
  }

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

  // The size of an item along the dock.
  function lengthOf(item) {
    return vertical ? item.height : item.width
  }

  // The row of the app item under the global position, or -1: going by
  // the place along the dock.
  function appRowAt(pos) {
    const along = dockMetrics.along(pos)
    for (let row = 0; row < apps.count; ++row) {
      const item = apps.itemAt(row)
      if (!item)
        continue
      const start = dockMetrics.along(item.mapToGlobal(0, 0))
      if (along >= start && along < start + lengthOf(item))
        return row
    }
    return -1
  }

  // How many docked apps lie before the global position along the dock:
  // where a new one goes.
  function dockedRowAt(pos) {
    const along = dockMetrics.along(pos)
    let row = 0
    for (let i = 0; i < apps.count; ++i) {
      const item = apps.itemAt(i)
      if (!item || !item.docked)
        continue
      if (dockMetrics.along(item.mapToGlobal(item.width / 2, item.height / 2)) < along)
        ++row
    }
    return row
  }

  function startDrag(app, pos) {
    endStaleDrag()
    dockMetrics.draggedKey = app.key
    dragIcon.start(root, app.iconName, app.iconItem.size, pos)
  }

  function moveDrag(app, pos) {
    dragIcon.moveTo(pos)
    dragIcon.removable = app.docked
        && dockMetrics.distanceOff(pos, root) > dockMetrics.dragRemoveDistance * panelThickness
    // Over the dock the app trades places with the one under the pointer.
    if (pos.x < root.x || pos.x >= root.x + root.width
        || pos.y < root.y || pos.y >= root.y + root.height)
      return
    const row = appRowAt(pos)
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
      if (dockMetrics.pluginDragged) {
        dockMetrics.pluginDragged.opacity = 1
        dockMetrics.pluginDragged = null
        root.sortPlugins()
      }
    }
  }

  // What was dragged before may still be on its way back, or its drag may
  // never have ended. Either way it is hidden until the drag icon is done.
  function endStaleDrag() {
    dragIcon.settle()
    if (dockMetrics.pluginDragged || dockMetrics.draggedKey !== "")
      dragIcon.drop()
  }

  function sortPlugins() {
    if (dockMetrics.pluginDragged)
      return
    fashionPlugins.sort()
    efficientPlugins.sort()
  }

  Connections {
    target: PluginSettings // qmllint disable unqualified
    function onSettingsChanged() { root.sortPlugins() }
  }

  // Moves a plugin dragged to `pos` past the one it is over, in its row.
  function movePlugin(item, pos) {
    if (pos.x < root.x || pos.x >= root.x + root.width
        || pos.y < root.y || pos.y >= root.y + root.height)
      return
    const row = item.parent
    const along = dockMetrics.along(pos)
    const items = row.order.filter((other) => other.visible && lengthOf(other) > 0)
    const from = items.indexOf(item)
    for (let i = 0; i < items.length; ++i) {
      const target = items[i]
      if (i === from)
        continue
      const start = dockMetrics.along(target.mapToGlobal(0, 0))
      const end = start + lengthOf(target)
      if (along < start || along >= end)
        continue
      if ((i > from && along >= end - lengthOf(item))
          || (i < from && along < start + lengthOf(item))) {
        const order = row.order.filter((other) => other !== item)
        order.splice(order.indexOf(target) + (i > from ? 1 : 0), 0, item)
        row.order = order
      }
      return
    }
  }

  property var pluginOrderAtStart: []
  property bool pluginDragLive: false

  Connections {
    target: dockMetrics

    function onItemDragStarted(item, pos) {
      root.endStaleDrag()
      dockMetrics.pluginDragged = item
      root.pluginOrderAtStart = item.parent.order.slice()
      root.pluginDragLive = true
      item.grabToImage((result) => {
        if (!root.pluginDragLive || dockMetrics.pluginDragged !== item)
          return
        // Its place stays, empty, while its picture follows the pointer.
        item.opacity = 0
        dragIcon.startPicture(root, result.url, item.width, item.height, pos)
      })
    }

    function onItemDragMoved(item, pos) {
      dragIcon.moveTo(pos)
      root.movePlugin(item, pos)
    }

    function onItemDragEnded(item, pos) {
      root.pluginDragLive = false
      const row = item.parent
      if (row.order.some((other, i) => other !== root.pluginOrderAtStart[i]))
        row.save()
      // The picture glides back to the item's place, centred on it.
      const centre = item.mapToGlobal(item.width / 2, item.height / 2)
      const size = Math.max(item.width, item.height)
      dragIcon.returnTo(Qt.point(centre.x - size / 2, centre.y - size / 2))
    }
  }

  // The panel's rectangle in the window, pushed off the screen edge by
  // `slide`.
  function panelRect(start, length, thickness, slide) {
    switch (edge) {
    case "top": return Qt.rect(start, -slide, length, thickness)
    case "left": return Qt.rect(-slide, start, thickness, length)
    case "right": return Qt.rect(width - thickness + slide, start, thickness, length)
    default: return Qt.rect(start, height - thickness + slide, length, thickness)
    }
  }

  function clipToWindow(r) {
    const left = Math.max(0, r.x)
    const top = Math.max(0, r.y)
    return Qt.rect(left, top,
                   Math.max(0, Math.min(width, r.x + r.width) - left),
                   Math.max(0, Math.min(height, r.y + r.height) - top))
  }

  // Input, and the blur behind, only where the panel shows. Hidden, a 2px
  // strip along the edge still takes the pointer, to bring the dock back.
  function updatePanel() {
    if (width <= 0 || height <= 0)
      return
    const panel = panelRect(Math.round(shownStart), Math.round(shownLength),
                            Math.round(shownThickness), Math.round(slide))
    // What of it is still on the screen.
    const shown = clipToWindow(panel)
    const strip = 2
    const across = vertical ? shown.width : shown.height
    const input = across >= strip ? shown
      : edge === "top" ? Qt.rect(panel.x, 0, panel.width, strip)
      : edge === "left" ? Qt.rect(0, panel.y, strip, panel.height)
      : edge === "right" ? Qt.rect(width - strip, panel.y, strip, panel.height)
      : Qt.rect(panel.x, height - strip, panel.width, strip)
    // What shows: the panel and its shadow, which takes no input.
    const s = shadow
    const cast = clipToWindow(Qt.rect(panel.x - s, panel.y - s,
                                      panel.width + 2 * s, panel.height + 2 * s))
    DockWindow.setPanelRect(input, cast.width > 0 && cast.height > 0 // qmllint disable unqualified
                            ? cast : input)
    if (!Gx.WindowEffects.isBlurSupported())
      return
    if (across > 0)
      Gx.WindowEffects.setBlurBehind(root, shown, Math.round(shownRadius))
    else
      Gx.WindowEffects.clearBlurBehind(root)
  }

  // Everything the dock shows. The pointer on it, the strip of a hidden
  // dock included, holds the dock: the
  // handler is on the parent of the items, which keeps it hovered while
  // an item under the pointer takes the hover itself.
  Item {
    anchors.fill: parent
    HoverHandler {
      id: dockHover
    }

    // A drag reaching the edge of a hidden dock brings it back, for a drop.
    DropArea {
      id: edgeDrop
      anchors.fill: parent
      enabled: root.hideProgress > 0
    }

    DockShadow {
      target: shownPanel
      edge: root.edge
      radius: root.shownRadius
      size: root.shadow
      peakAlpha: dockMetrics.shadowAlpha
      visible: root.shadow > 0 && root.hideProgress < 1
    }

    // The panel as it shows, which clips the items while it morphs.
    Item {
      id: shownPanel
      readonly property rect area: root.panelRect(root.shownStart, root.shownLength,
                                                  root.shownThickness, root.slide)
      x: area.x
      y: area.y
      width: area.width
      height: area.height
      clip: root.morphing

      // Panel background. The fashion panel rounds only the corners away
      // from the screen edge. One shape: the colour is see-through, and a
      // second shape over the other corners would darken where the two
      // overlap. The modern look lifts it a shade towards the screen, away
      // from the edge the light comes from.
      Rectangle {
        id: panelBackground
        // Whether the side into the screen is where the gradient starts.
        readonly property bool innerFirst: root.edge === "bottom" || root.edge === "right"

        readonly property int glass: dockMetrics.modern ? 1 : 0
        readonly property int glassEnds: dockMetrics.fashion ? glass : 0
        readonly property real round: Math.max(0, root.shownRadius - glass)
        anchors.fill: parent
        anchors.topMargin: root.edge === "bottom" ? glass
                         : root.edge === "top" ? 0 : glassEnds
        anchors.bottomMargin: root.edge === "top" ? glass
                            : root.edge === "bottom" ? 0 : glassEnds
        anchors.leftMargin: root.edge === "right" ? glass
                          : root.edge === "left" ? 0 : glassEnds
        anchors.rightMargin: root.edge === "left" ? glass
                           : root.edge === "right" ? 0 : glassEnds
        topLeftRadius: root.edge === "bottom" || root.edge === "right" ? round : 0
        topRightRadius: root.edge === "bottom" || root.edge === "left" ? round : 0
        bottomLeftRadius: root.edge === "top" || root.edge === "right" ? round : 0
        bottomRightRadius: root.edge === "top" || root.edge === "left" ? round : 0
        color: dockMetrics.panelColor
        gradient: dockMetrics.modern ? panelDepth : null

        Gradient {
          id: panelDepth
          orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical
          GradientStop {
            position: 0
            color: panelBackground.innerFirst ? dockMetrics.panelLift : dockMetrics.panelColor
          }
          GradientStop {
            position: 1
            color: panelBackground.innerFirst ? dockMetrics.panelColor : dockMetrics.panelLift
          }
        }

        Rectangle {
          id: sheen
          readonly property real near: panelBackground.innerFirst ? 0 : 1
          visible: dockMetrics.modern
          anchors.fill: parent
          topLeftRadius: parent.topLeftRadius
          topRightRadius: parent.topRightRadius
          bottomLeftRadius: parent.bottomLeftRadius
          bottomRightRadius: parent.bottomRightRadius
          gradient: Gradient {
            orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical
            GradientStop {
              position: sheen.near
              color: Qt.rgba(1, 1, 1, dockMetrics.glassSheen)
            }
            GradientStop {
              position: Math.abs(sheen.near - 0.15)
              color: Qt.rgba(1, 1, 1, dockMetrics.glassSheen * 0.45)
            }
            GradientStop {
              position: Math.abs(sheen.near - 0.45)
              color: Qt.rgba(1, 1, 1, 0)
            }
          }
        }
      }

      GlassRim {
        readonly property int overrun: dockMetrics.fashion ? 0 : 2
        visible: dockMetrics.modern
        anchors.centerIn: parent
        width: (root.vertical ? parent.height : parent.width) + 2 * overrun
        height: root.vertical ? parent.width : parent.height
        rotation: root.edge === "top" ? 180 : root.edge === "left" ? 90
                : root.edge === "right" ? -90 : 0
        radius: root.shownRadius
        clearColor: dockMetrics.glassClear
        panelColor: dockMetrics.panelColor
        lightColor: dockMetrics.glassLight
      }

      // The items, laid out for the panel as it ends up, along the screen
      // edge in window coordinates.
      Item {
        id: stage
        x: root.vertical ? (root.edge === "right" ? root.shownThickness - root.panelThickness : 0)
                         : -root.shownStart
        y: root.vertical ? -root.shownStart
                         : (root.edge === "bottom" ? root.shownThickness - root.panelThickness : 0)
        width: root.vertical ? root.panelThickness : root.windowLength
        height: root.vertical ? root.windowLength : root.panelThickness

        // Right click on the empty panel.
        MouseArea {
          id: panelArea
          x: root.vertical ? 0 : root.panelStart
          y: root.vertical ? root.panelStart : 0
          width: root.vertical ? parent.width : root.panelLength
          height: root.vertical ? root.panelLength : parent.height
          acceptedButtons: Qt.RightButton
          onClicked: (mouse) => dockMenu.openAt(panelArea, mouse.x, mouse.y)

          DockMenu {
            id: dockMenu
            onOpened: dockMetrics.menuOpen = true
            onClosed: dockMetrics.menuOpen = false

            DockMenu {
              title: qsTr("Mode")
              // Each mode as the original draws it, and in GXDE's own look.
              Repeater {
                model: [
                  { fashion: true, modern: true, title: qsTr("Fashion Mode (GXDE)") },
                  { fashion: true, modern: false, title: qsTr("Fashion Mode (Original)") },
                  { fashion: false, modern: true, title: qsTr("Efficient Mode (GXDE)") },
                  { fashion: false, modern: false, title: qsTr("Efficient Mode (Original)") },
                ]
                ChoiceMenuItem {
                  required property var modelData
                  text: modelData.title
                  selected: dockMetrics.fashion === modelData.fashion
                            && dockMetrics.modern === modelData.modern
                  onTriggered: {
                    // qmllint disable unqualified
                    DockSettings.modern = modelData.modern
                    DockSettings.fashionMode = modelData.fashion
                    // qmllint enable unqualified
                  }
                }
              }
            }

            DockMenu {
              title: qsTr("Location")
              Repeater {
                model: [
                  { value: "top", title: qsTr("Top") },
                  { value: "bottom", title: qsTr("Bottom") },
                  { value: "left", title: qsTr("Left") },
                  { value: "right", title: qsTr("Right") },
                ]
                ChoiceMenuItem {
                  required property var modelData
                  text: modelData.title
                  selected: DockSettings.position === modelData.value // qmllint disable unqualified
                  onTriggered: DockSettings.position = modelData.value // qmllint disable unqualified
                }
              }
            }

            // Efficient mode (GXDE): Centered icons mode
            DockMenu {
              title: qsTr("Icon Position")
              listed: !dockMetrics.fashion && dockMetrics.modern
              ChoiceMenuItem {
                text: root.vertical ? qsTr("Align Top") : qsTr("Align Left")
                selected: !DockSettings.centered // qmllint disable unqualified
                onTriggered: DockSettings.centered = false // qmllint disable unqualified
              }
              ChoiceMenuItem {
                text: qsTr("Center")
                selected: DockSettings.centered // qmllint disable unqualified
                onTriggered: DockSettings.centered = true // qmllint disable unqualified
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
              title: qsTr("Status")
              Repeater {
                model: [
                  { value: "keep-showing", title: qsTr("Keep Shown") },
                  { value: "keep-hidden", title: qsTr("Keep Hidden") },
                  { value: "smart-hide", title: qsTr("Smart Hide") },
                ]
                ChoiceMenuItem {
                  required property var modelData
                  text: modelData.title
                  selected: DockSettings.hideMode === modelData.value // qmllint disable unqualified
                  onTriggered: DockSettings.hideMode = modelData.value // qmllint disable unqualified
                }
              }
            }

            DockMenu {
              title: qsTr("Plugins")
              Repeater {
                model: root.switchablePlugins
                ChoiceMenuItem {
                  required property var modelData
                  readonly property bool shown: modelData.name !== "trash" || dockMetrics.fashion
                  visible: shown
                  height: shown ? implicitHeight : 0
                  text: modelData.title
                  selected: dockMetrics.pluginOn(modelData.name)
                  onTriggered: dockMetrics.setPluginOn(modelData.name, !selected)
                }
              }
            }

            ChoiceMenuItem {
              text: qsTr("Window Split")
              selected: DockSettings.windowSplit // qmllint disable unqualified
              onTriggered: DockSettings.windowSplit = !selected // qmllint disable unqualified
            }

            // Off, the windows of every workspace are in the dock.
            ChoiceMenuItem {
              readonly property bool shown: TaskModel.hasWorkspaces // qmllint disable unqualified
              text: qsTr("Current Workspace Only")
              visible: shown
              height: shown ? implicitHeight : 0
              selected: DockSettings.currentWorkspaceOnly // qmllint disable unqualified
              onTriggered: DockSettings.currentWorkspaceOnly = !selected // qmllint disable unqualified
            }

            // Listed only when a system monitor is installed, as the original.
            DockMenuItem {
              readonly property bool shown: DockActions.systemMonitorProgram() !== "" // qmllint disable unqualified
              text: qsTr("System Monitor")
              visible: shown
              height: shown ? implicitHeight : 0
              onTriggered: DockActions.startSystemMonitor() // qmllint disable unqualified
            }
          }
        }

        // Apps dragged in from the launcher or a file manager are docked where
        // they are dropped.
        DropArea {
          id: stageDrop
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
            TaskModel.dockAt(id, root.dockedRowAt(pos)) // qmllint disable unqualified
            drop.acceptProposedAction()
          }
        }

        DockLine {
          id: efficientStart
          visible: !dockMetrics.fashion
          vertical: root.vertical
          x: root.vertical ? Math.round((parent.width - width) / 2) : dockMetrics.panelMargin
          y: root.vertical ? dockMetrics.panelMargin : Math.round((parent.height - height) / 2)

          LauncherItem { metrics: dockMetrics }
        }

        DockLine {
          id: efficientRow

          readonly property bool centered: dockMetrics.modern
                                           && DockSettings.centered // qmllint disable unqualified
          readonly property int start: {
            const from = root.vertical ? efficientStart.y + efficientStart.height
                                       : efficientStart.x + efficientStart.width
            if (!centered)
              return from
            const to = root.vertical ? efficientEnd.y : efficientEnd.x
            const length = root.vertical ? height : width
            return from + Math.max(0, Math.round((to - from - length) / 2))
          }
          // Slides there when the choice changes, or apps come and go.
          property real along: start
          Behavior on along {
            enabled: efficientRow.visible && !root.morphing && root.settledLength > 0
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
          }

          visible: !dockMetrics.fashion
          vertical: root.vertical
          x: root.vertical ? Math.round((parent.width - width) / 2) : Math.round(along)
          y: root.vertical ? Math.round(along) : Math.round((parent.height - height) / 2)

          Repeater {
            id: efficientApps
            model: dockMetrics.fashion ? null : TaskModel // qmllint disable unqualified
            delegate: appDelegate
          }
        }

        DockLine {
          id: efficientEnd
          visible: !dockMetrics.fashion
          vertical: root.vertical
          x: root.vertical ? Math.round((parent.width - width) / 2) : parent.width - width
          y: root.vertical ? parent.height - height : Math.round((parent.height - height) / 2)

          TrayArea {
            id: efficientTray
            metrics: dockMetrics
          }
          // The system trays and the plugins, in the order the user drags
          // them to, the tray icons before them and show desktop after.
          PluginRow {
            id: efficientPlugins
            vertical: root.vertical
            mode: 1
            areas: [efficientStatus, efficientPluginArea]

            StatusArea {
              id: efficientStatus
              metrics: dockMetrics
            }
            PluginArea {
              id: efficientPluginArea
              metrics: dockMetrics
            }
            DateTimeItem {
              visible: dockMetrics.pluginOn("datetime")
              metrics: dockMetrics
            }
          }
          ShowDesktopItem { metrics: dockMetrics }
        }

        // Fashion mode, in the middle of the panel.
        DockLine {
          id: fashionRow
          visible: dockMetrics.fashion
          vertical: root.vertical
          x: root.vertical ? Math.round((parent.width - width) / 2)
                           : root.panelStart + Math.round((root.panelLength - implicitWidth) / 2)
          y: root.vertical ? root.panelStart + Math.round((root.panelLength - implicitHeight) / 2)
                           : Math.round((parent.height - height) / 2)

          LauncherItem { metrics: dockMetrics }
          Repeater {
            id: fashionApps
            model: dockMetrics.fashion ? TaskModel : null // qmllint disable unqualified
            delegate: appDelegate
          }
          FashionTray { metrics: dockMetrics }
          // The plugins after the tray, in the order the user drags them to.
          PluginRow {
            id: fashionPlugins
            vertical: root.vertical
            mode: 0
            // The original counts the fashion tray first.
            firstPlace: 2
            areas: [fashionPluginArea]

            DateTimeItem {
              visible: dockMetrics.pluginOn("datetime")
              metrics: dockMetrics
            }
            PluginArea {
              id: fashionPluginArea
              metrics: dockMetrics
            }
            TrashItem {
              visible: dockMetrics.pluginOn("trash")
              metrics: dockMetrics
            }
          }
        }
      }
    }
  }
}
