// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The original dock's plugins beside the system trays: the on-screen
// keyboard, the camera and microphone warnings, notifications, shutdown,
// the system monitors and grand search, in the original's order. Each shows
// when it is turned on and, for those that start something, when that is
// installed.
//
// Only a place to declare them: the PluginRow it is in takes them over. Not
// a DockLine, as a positioner marks its hidden items as not to be drawn, and
// one taken out of it hidden keeps the mark: it never shows nor answers.
Item {
  id: root

  required property DockMetrics metrics
  readonly property bool fashion: metrics.fashion
  readonly property bool holdsCells: true

  // qmllint disable unqualified

  // What the plugins start, looked for once.
  // The on-screen keyboard: Kylin's on Fcitx 5 where it is installed, as in
  // the original, or else Onboard.
  readonly property bool fcitxKeyboard: DockActions.fcitxKeyboard()
  readonly property bool hasOnboard: fcitxKeyboard || DockActions.hasProgram("onboard")
  readonly property bool hasSystemMonitor:
    DockActions.hasProgram("deepin-system-monitor-plugin-popup")
  readonly property bool hasGrandSearch: DockActions.hasProgram("dde-grand-search")
  // Read when the shutdown menu opens.
  property bool hasSwap: false

  // The camera and microphone icons blink between red and white.
  property bool blinkRed: true

  function openMenu(menu, item) {
    menu.openAt(item.area, item.area.mouseX, item.area.mouseY)
  }

  function usageTip() {
    const lines = []
    if (DeviceUsage.cameraInUse) {
      lines.push(DeviceUsage.cameraUsers.length > 0
        ? qsTr("Camera is being used by %1").arg(DeviceUsage.cameraUsers.slice(0, 5).join(", "))
        : qsTr("Camera is being used"))
    }
    if (DeviceUsage.microphoneInUse) {
      lines.push(DeviceUsage.microphoneUsers.length > 0
        ? qsTr("Microphone is being used by %1").arg(DeviceUsage.microphoneUsers.slice(0, 5).join(", "))
        : qsTr("Microphone is being used"))
    }
    return lines.join("; ")
  }

  // A speed as the system monitor writes it.
  function rate(bytes) {
    const units = ["B/s", "KB/s", "MB/s", "GB/s"]
    let value = bytes
    let unit = 0
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024
      ++unit
    }
    return value.toFixed(1) + units[unit]
  }

  function systemMonitorTip() {
    return qsTr("Processor: %1").arg(SystemStats.cpu.toFixed(1) + "%")
         + "    ↓ " + rate(SystemStats.downRate) + "\n"
         + qsTr("Memory: %1").arg(SystemStats.memory.toFixed(1) + "%")
         + "    ↑ " + rate(SystemStats.upRate)
  }

  Timer {
    interval: 500
    repeat: true
    running: cameraItem.visible || microphoneItem.visible
    onTriggered: root.blinkRed = !root.blinkRed
    onRunningChanged: root.blinkRed = true
  }

  // A magnifier, 18px.
  component SearchGlyph: Shape {
    width: 18
    height: 18
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: "white"
      strokeWidth: 1.3
      fillColor: "transparent"
      PathAngleArc { centerX: 7.5; centerY: 7.5; radiusX: 6.3; radiusY: 6.3; sweepAngle: 360 }
    }
    ShapePath {
      strokeColor: "white"
      strokeWidth: 2.4
      capStyle: ShapePath.RoundCap
      fillColor: "transparent"
      startX: 12.4; startY: 12.4
      PathLine { x: 16.3; y: 16.3 }
    }
  }

  // A ring around a pulse over a filled dial, 20px.
  component MonitorGlyph: Shape {
    width: 20
    height: 20
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: "white"
      strokeWidth: 1.5
      fillColor: "transparent"
      PathAngleArc { centerX: 10; centerY: 10; radiusX: 9; radiusY: 9; sweepAngle: 360 }
    }
    ShapePath {
      strokeColor: "transparent"
      fillColor: "white"
      startX: 3.6; startY: 11.5
      PathLine { x: 6.2; y: 11.5 }
      PathLine { x: 8.1; y: 6.2 }
      PathLine { x: 10.2; y: 11.5 }
      PathLine { x: 11.8; y: 9 }
      PathLine { x: 13.4; y: 11.5 }
      PathLine { x: 16.4; y: 11.5 }
      PathArc { x: 3.6; y: 11.5; radiusX: 6.5; radiusY: 6.5 }
    }
  }

  PluginItem {
    id: onboardItem
    sortPlugin: "onboard"
    sortName: "pos_onboard"
    sortDefaults: [2, 4]
    visible: root.hasOnboard && root.metrics.pluginOn("onboard")
    metrics: root.metrics
    iconName: "deepin-virtualkeyboard-symbolic|input-keyboard-symbolic"
    fashionIconName: "deepin-virtualkeyboard|input-keyboard"
    tipText: qsTr("Virtual Keyboard")
    onClicked: DockActions.toggleOnboard()
    onRightClicked: root.openMenu(onboardMenu, onboardItem)

    DockMenu {
      id: onboardMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      // Kylin's keyboard has no settings of its own here.
      DockMenuItem {
        enabled: !root.fcitxKeyboard
        text: qsTr("Settings")
        onTriggered: DockActions.launch("onboard-settings")
      }
    }
  }

  PluginItem {
    id: cameraItem
    sortPlugin: "permission-monitor"
    sortName: "pos_permission-monitor"
    sortDefaults: [2, 7]
    visible: DeviceUsage.cameraInUse && root.metrics.pluginOn("permission-monitor")
    metrics: root.metrics
    iconName: "camera-web-symbolic|camera-video-symbolic~"
              + (root.blinkRed ? "f44336" : "ffffff")
    tipText: root.usageTip()
  }

  PluginItem {
    id: microphoneItem
    sortPlugin: "permission-monitor"
    sortName: "pos_microphone"
    sortDefaults: [2, 7]
    visible: DeviceUsage.microphoneInUse && root.metrics.pluginOn("permission-monitor")
    metrics: root.metrics
    iconName: "audio-input-microphone-symbolic~" + (root.blinkRed ? "f44336" : "ffffff")
    tipText: root.usageTip()
  }

  PluginItem {
    id: notifyItem
    sortPlugin: "notify"
    sortName: "pos_notify"
    sortDefaults: [2, 5]
    visible: !root.fashion && root.metrics.pluginOn("notify")
    metrics: root.metrics
    iconName: "notification-symbolic"
    // The original bell is drawn a size smaller than a full 16px icon.
    iconSize: 12
    tipText: qsTr("Notify")
    onClicked: DockActions.showNotifications()
    onRightClicked: root.openMenu(notifyMenu, notifyItem)

    DockMenu {
      id: notifyMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        text: qsTr("Open Control Center")
        onTriggered: DockActions.showControlCenter()
      }
    }
  }

  FashionNotifyItem {
    visible: root.fashion && root.metrics.pluginOn("notify")
    metrics: root.metrics
  }

  PluginItem {
    id: shutdownItem
    sortPlugin: "shutdown"
    sortName: "pos_shutdown"
    sortDefaults: [2, 5]
    visible: root.metrics.pluginOn("shutdown")
    metrics: root.metrics
    iconName: "system-shutdown-symbolic"
    fashionIconName: "system-shutdown"
    tipText: qsTr("Power")
    onClicked: DockActions.showShutdown()
    onRightClicked: {
      root.hasSwap = DockActions.hasSwap()
      root.openMenu(shutdownMenu, shutdownItem)
    }

    DockMenu {
      id: shutdownMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: {
        root.metrics.menuOpen = false
        // For the next time: users come and go rarely.
        DockActions.refreshUsers()
      }
      DockMenuItem {
        text: qsTr("Shut down")
        onTriggered: DockActions.shutdownAction("Shutdown")
      }
      DockMenuItem {
        text: qsTr("Restart")
        onTriggered: DockActions.shutdownAction("Restart")
      }
      DockMenuItem {
        text: qsTr("Suspend")
        onTriggered: DockActions.shutdownAction("Suspend")
      }
      // Items left out keep no height: a menu counts its items as hidden
      // until it shows.
      DockMenuItem {
        visible: root.hasSwap
        height: root.hasSwap ? implicitHeight : 0
        text: qsTr("Hibernate")
        onTriggered: DockActions.shutdownAction("Hibernate")
      }
      DockMenuItem {
        text: qsTr("Lock")
        onTriggered: DockActions.lockScreen()
      }
      DockMenuItem {
        text: qsTr("Log out")
        onTriggered: DockActions.shutdownAction("Logout")
      }
      DockMenuItem {
        visible: DockActions.multipleUsers
        height: DockActions.multipleUsers ? implicitHeight : 0
        text: qsTr("Switch account")
        onTriggered: DockActions.shutdownAction("SwitchUser")
      }
      DockMenuItem {
        text: qsTr("Power settings")
        onTriggered: DockActions.showControlCenterModule("power")
      }
    }
  }

  PluginItem {
    id: systemMonitorItem
    sortPlugin: "system-monitor"
    sortName: "pos_system-monitor"
    sortDefaults: [3, 6]
    visible: root.hasSystemMonitor && root.metrics.pluginOn("system-monitor")
    metrics: root.metrics
    plated: true
    glyph: MonitorGlyph {}
    tipText: root.systemMonitorTip()
    onClicked: DockActions.toggleSystemMonitorPopup()
    onRightClicked: root.openMenu(systemMonitorMenu, systemMonitorItem)

    DockMenu {
      id: systemMonitorMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        text: qsTr("Open")
        onTriggered: DockActions.openSystemMonitor()
      }
    }
  }

  PluginItem {
    id: grandSearchItem
    sortPlugin: "grand-search"
    sortName: "pos_grand-search"
    sortDefaults: [3, 6]
    visible: root.hasGrandSearch && root.metrics.pluginOn("grand-search")
    metrics: root.metrics
    glyph: SearchGlyph {}
    tipText: qsTr("Grand Search")
    onClicked: DockActions.toggleGrandSearch()
    onRightClicked: root.openMenu(grandSearchMenu, grandSearchItem)

    DockMenu {
      id: grandSearchMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        text: qsTr("Search settings")
        onTriggered: DockActions.showGrandSearchSettings()
      }
    }
  }

  SysMonitorItem {
    visible: root.metrics.pluginOn("sys_monitor")
    metrics: root.metrics
  }

  // qmllint enable unqualified
}
