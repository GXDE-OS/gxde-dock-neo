// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// Sound, network, power and bluetooth, the original dock's system trays, in
// its order and with its theme icons, each with the click, the menu and the
// panel the original's plugin has.
//
// In the fashion tray they stand in a line of their own. In efficient mode
// the PluginRow takes them over, and they must not have been in a positioner
// before: see PluginArea.
Item {
  id: root

  required property DockMetrics metrics
  // The fashion tray's look: icons on plates, no texts, no bell.
  property bool plates: false
  // Which items show: "all", or in the fashion tray "normal" for the ones
  // that fold away and "held" for the held ones.
  property string group: "all"
  // How many items show.
  readonly property int count: {
    let count = 0
    for (const cell of [soundCell, wirelessCell, wiredCell, powerCell, bluetoothCell]) {
      if (cell.wanted)
        ++count
    }
    return count
  }

  // A fashion tray item was dragged, to global positions.
  signal cellDragStarted(PluginCell cell, point pos)
  signal cellDragMoved(PluginCell cell, point pos)
  signal cellDragEnded(PluginCell cell, point pos)

  // qmllint disable unqualified

  readonly property var defaultSink: {
    for (const sink of VolumeHandler.sinks) {
      if (sink.is_default)
        return sink
    }
    return null
  }

  readonly property var battery: {
    const combined = BatteryHandler.combined_battery
    return combined.percentage !== undefined ? combined : null
  }

  readonly property var wlan: NetworkHandler.currentWlanNetwork
  readonly property var ethernet: {
    for (const device of NetworkHandler.ethernetDevices) {
      if (device.isConnected)
        return device
    }
    return NetworkHandler.ethernetDevices.length > 0 ? NetworkHandler.ethernetDevices[0] : null
  }

  // Whether an item is held in the fashion tray, as the original keeps it.
  function held(plugin, key) {
    const settings = PluginSettings.settings[plugin]
    return settings !== undefined && settings["holded_" + key] === true
  }

  // Whether an item of this plugin belongs to this area's group.
  function inGroup(plugin, key) {
    return group === "all" || held(plugin, key) === (group === "held")
  }

  function volumeIcon() {
    if (!defaultSink || defaultSink.muted)
      return "audio-volume-muted-symbolic"
    // The original's steps: two thirds and one third.
    const volume = defaultSink.volume
    if (volume * 3 >= 200)
      return "audio-volume-high-symbolic"
    if (volume * 3 >= 100)
      return "audio-volume-medium-symbolic"
    return "audio-volume-low-symbolic"
  }

  function wirelessIcon() {
    if (!NetworkHandler.wlanDeviceEnabled)
      return "wireless-disabled-symbolic"
    // The backend reports an empty status for a working connection.
    const network = wlan
    if (!network || !network.ssid || network.status === "connecting"
        || network.status === "pending_auth" || network.status === "failed")
      return "wireless-0-symbolic"
    if (network.status === "no_internet")
      return "network-wireless-offline-symbolic"
    // The theme has even steps from 0 to 80.
    const strength = network.strength
    const step = strength >= 100 ? 80 : strength < 20 ? 0
                                 : Math.floor(strength / 20) * 20
    return "wireless-" + step + "-symbolic"
  }

  function wirelessTip() {
    if (!NetworkHandler.wlanDeviceEnabled)
      return qsTr("Wireless Network")
    const network = wlan
    if (!network || !network.ssid)
      return qsTr("Not connected")
    if (network.status === "connecting" || network.status === "pending_auth")
      return qsTr("Connecting")
    if (network.status === "failed")
      return qsTr("Not connected")
    if (network.status === "no_internet")
      return qsTr("Connected but no Internet access")
    return qsTr("Wireless connection: %1").arg(network.ssid)
  }

  function wiredTip() {
    if (!ethernet)
      return qsTr("Unknown")
    if (ethernet.isConnected)
      return NetworkHandler.loginRequired ? qsTr("Connected but no Internet access")
                                          : qsTr("Connected")
    return ethernet.status === "unplugged" ? qsTr("No Network") : qsTr("Not connected")
  }

  function batteryIcon() {
    const level = battery.percentage
    const step = level < 10 ? "000" : level < 30 ? "020" : level < 50 ? "040"
               : level < 70 ? "060" : level < 90 ? "080" : "100"
    return "battery-" + step + (battery.plugged ? "-plugged" : "")
         + "-symbolic"
  }

  function batteryTip() {
    const level = battery.percentage + "%"
    const health = battery.capacity || 0
    const seconds = battery.seconds_remaining || 0
    const hours = Math.floor(seconds / 3600)
    const minutes = Math.floor(seconds % 3600 / 60)
    if (battery.fully_charged)
      return health > 0 ? qsTr("Charged %1, Health: %2%").arg(level).arg(health)
                        : qsTr("Capacity %1, fully charged").arg(level)
    if (seconds <= 0)
      return qsTr("Capacity %1").arg(level)
    if (battery.is_charging) {
      if (health > 0)
        return hours > 0
          ? qsTr("Charging %1, %2 hr %3 min until full, health: %4%").arg(level).arg(hours).arg(minutes).arg(health)
          : qsTr("Charging %1, %2 min until full, health: %3%").arg(level).arg(minutes).arg(health)
      return hours > 0
        ? qsTr("Charging %1, %2 hr %3 min until full").arg(level).arg(hours).arg(minutes)
        : qsTr("Charging %1, %2 min until full").arg(level).arg(minutes)
    }
    if (health > 0)
      return hours > 0
        ? qsTr("Capacity %1, %2 hr %3 min remaining, Health: %4%").arg(level).arg(hours).arg(minutes).arg(health)
        : qsTr("Capacity %1, %2 min remaining, Health: %3%").arg(level).arg(minutes).arg(health)
    return hours > 0
      ? qsTr("Capacity %1, %2 hr %3 min remaining").arg(level).arg(hours).arg(minutes)
      : qsTr("Capacity %1, %2 min remaining").arg(level).arg(minutes)
  }

  function bluetoothTip() {
    if (!BluetoothHandler.bluetoothEnabled)
      return qsTr("Turned off")
    const lines = []
    for (const device of BluetoothHandler.devices) {
      if (device.state === "connected")
        lines.push(qsTr("%1 connected").arg(device.name))
    }
    return lines.length > 0 ? lines.join("\n") : qsTr("Bluetooth")
  }

  // Opens a cell's menu where the pointer is.
  function openMenu(menu, cell) {
    menu.openAt(cell.area, cell.area.mouseX, cell.area.mouseY)
  }

  implicitWidth: line.width
  implicitHeight: line.height
  width: implicitWidth
  height: implicitHeight
  // A fashion tray area stays, 0 wide when empty, so that a drag one of
  // its items carries goes on when the item changes groups.
  visible: plates || count > 0

  DockLine {
    id: line
    vertical: root.metrics.vertical
    spacing: root.metrics.fashionTraySpacing
  }

  Component.onCompleted: {
    if (!plates)
      return
    for (const cell of [soundCell, wirelessCell, wiredCell, powerCell, bluetoothCell])
      cell.parent = line
  }

  // What every item has: the look, and drags passed on.
  component Cell: PluginCell {
    id: cell
    // Whether the item shows: set by each. A plate left out keeps a width
    // of 0 rather than going invisible, for the same reason as above.
    property bool wanted: true
    visible: wanted || root.plates
    width: wanted ? implicitWidth : 0
    metrics: root.metrics
    plate: root.plates
    sortPlugin: pluginName
    sortName: itemKey !== "" ? "pos_" + itemKey : ""
    dragged: root.plates && root.metrics.trayDragged === "plugin/" + pluginName + "/" + itemKey
    onDragStarted: (pos) => root.cellDragStarted(cell, pos)
    onDragMoved: (pos) => root.cellDragMoved(cell, pos)
    onDragEnded: (pos) => root.cellDragEnded(cell, pos)
  }

  Cell {
    id: soundCell
    pluginName: "sound"
    sortDefaults: [1, 1]
    itemKey: "sound-item-key"
    wanted: root.metrics.pluginOn(pluginName) && root.inGroup(pluginName, itemKey)
    iconName: root.volumeIcon()
    tipText: root.defaultSink ? qsTr("Current Volume %1").arg(root.defaultSink.volume + "%") : ""
    tipEnabled: !soundPanel.opened
    wheelEnabled: root.defaultSink !== null
    onClicked: soundPanel.toggle(soundCell)
    onRightClicked: root.openMenu(soundMenu, soundCell)
    // The original steps 1% a notch, up to 150%.
    onWheelStep: (step) => VolumeHandler.setSinkVolume(
      root.defaultSink.index, Math.max(0, Math.min(150, root.defaultSink.volume + step)))

    DockMenu {
      id: soundMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        enabled: root.defaultSink !== null
        text: root.defaultSink && root.defaultSink.muted ? qsTr("Unmute") : qsTr("Mute")
        onTriggered: VolumeHandler.setSinkMute(root.defaultSink.index, !root.defaultSink.muted)
      }
      DockMenuItem {
        text: qsTr("Audio Settings")
        onTriggered: DockActions.showControlCenterModule("sound")
      }
    }
  }

  Cell {
    id: wirelessCell
    pluginName: "network"
    sortDefaults: [2, 2]
    itemKey: NetworkHandler.selectedWlanDevice
    wanted: NetworkHandler.showWlanIcon && root.metrics.pluginOn(pluginName)
            && root.inGroup(pluginName, itemKey)
    iconName: root.wirelessIcon()
    tipText: root.wirelessTip()
    tipEnabled: !networkPanel.opened
    onClicked: networkPanel.toggle(wirelessCell)
    onRightClicked: root.openMenu(wirelessMenu, wirelessCell)

    DockMenu {
      id: wirelessMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        text: NetworkHandler.wlanDeviceEnabled ? qsTr("Disable network") : qsTr("Enable network")
        onTriggered: NetworkHandler.setWlanDeviceEnabled(!NetworkHandler.wlanDeviceEnabled)
      }
      DockMenuItem {
        text: qsTr("Network settings")
        onTriggered: DockActions.showControlCenterModule("network")
      }
    }
  }

  Cell {
    id: wiredCell
    pluginName: "network"
    sortDefaults: [2, 2]
    itemKey: root.ethernet ? root.ethernet.path : ""
    wanted: NetworkHandler.showEthernetIcon && root.metrics.pluginOn(pluginName)
            && root.inGroup(pluginName, itemKey)
    iconName: NetworkHandler.ethernetIcon === "cancel" ? "network-offline-symbolic"
                                                       : "network-wired-symbolic"
    tipText: root.wiredTip()
    onClicked: DockActions.showControlCenterModule("network")
    onRightClicked: root.openMenu(wiredMenu, wiredCell)

    DockMenu {
      id: wiredMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        enabled: root.ethernet !== null
        text: root.ethernet && root.ethernet.isConnected ? qsTr("Disable network")
                                                         : qsTr("Enable network")
        onTriggered: {
          if (root.ethernet.isConnected)
            NetworkHandler.disconnectEthernet(root.ethernet.path)
          else
            NetworkHandler.connectEthernet(root.ethernet.path)
        }
      }
      DockMenuItem {
        text: qsTr("Network settings")
        onTriggered: DockActions.showControlCenterModule("network")
      }
    }
  }

  Cell {
    id: powerCell
    pluginName: "power"
    sortDefaults: [3, 3]
    itemKey: "power"
    wanted: root.battery !== null && root.metrics.pluginOn(pluginName)
            && root.inGroup(pluginName, itemKey)
    iconName: root.battery ? root.batteryIcon() : ""
    label: root.battery && !root.plates ? root.battery.percentage + "%" : ""
    tipText: root.battery ? root.batteryTip() : ""
    onClicked: DockActions.showControlCenterModule("power")
    onRightClicked: root.openMenu(powerMenu, powerCell)

    DockMenu {
      id: powerMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        text: qsTr("Power settings")
        onTriggered: DockActions.showControlCenterModule("power")
      }
    }
  }

  Cell {
    id: bluetoothCell
    pluginName: "bluetooth"
    sortDefaults: [3, 3]
    itemKey: "bluetooth"
    wanted: BluetoothHandler.adapters.length > 0 && root.metrics.pluginOn(pluginName)
            && root.inGroup(pluginName, itemKey)
    glyph: BluetoothGlyph {
      on: BluetoothHandler.bluetoothEnabled
    }
    tipText: root.bluetoothTip()
    tipEnabled: !bluetoothPanel.opened
    onClicked: bluetoothPanel.toggle(bluetoothCell)
    onRightClicked: root.openMenu(bluetoothMenu, bluetoothCell)

    DockMenu {
      id: bluetoothMenu
      onOpened: root.metrics.menuOpen = true
      onClosed: root.metrics.menuOpen = false
      DockMenuItem {
        text: BluetoothHandler.bluetoothEnabled ? qsTr("Turn off") : qsTr("Turn on")
        onTriggered: BluetoothHandler.setEnabled(!BluetoothHandler.bluetoothEnabled)
      }
      DockMenuItem {
        text: qsTr("Bluetooth settings")
        onTriggered: DockActions.showControlCenterModule("bluetooth")
      }
    }
  }

  PluginPanel {
    id: soundPanel
    metrics: root.metrics
    Loader {
      active: soundPanel.active
      sourceComponent: SoundPanel {
        metrics: root.metrics
        sink: root.defaultSink
      }
    }
  }

  PluginPanel {
    id: networkPanel
    metrics: root.metrics
    onOpened: networkContent.item.refresh()
    Loader {
      id: networkContent
      active: networkPanel.active
      sourceComponent: NetworkPanel {
        metrics: root.metrics
      }
    }
  }

  PluginPanel {
    id: bluetoothPanel
    metrics: root.metrics
    onOpened: BluetoothHandler.setDiscovering(true)
    onClosed: BluetoothHandler.setDiscovering(false)
    Loader {
      active: bluetoothPanel.active
      sourceComponent: BluetoothPanel {
        metrics: root.metrics
        onDone: bluetoothPanel.close()
      }
    }
  }

  // qmllint enable unqualified
}
