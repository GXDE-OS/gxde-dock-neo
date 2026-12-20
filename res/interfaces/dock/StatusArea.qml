// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// Sound, network, power, bluetooth and notifications, in the order and with
// the theme icons of the original dock.
Row {
  id: root

  required property DockMetrics metrics

  // qmllint disable unqualified

  readonly property var defaultSink: {
    for (const sink of VolumeHandler.sinks) {
      if (sink.is_default)
        return sink
    }
    return null
  }

  readonly property var battery: BatteryHandler.has_builtin_battery
    && BatteryHandler.builtin_batteries.length > 0
    ? BatteryHandler.builtin_batteries[0] : null

  function volumeIcon() {
    if (!defaultSink || defaultSink.muted)
      return "audio-volume-muted-symbolic"
    const volume = defaultSink.volume
    if (volume >= 66)
      return "audio-volume-high-symbolic"
    if (volume >= 33)
      return "audio-volume-medium-symbolic"
    return "audio-volume-low-symbolic"
  }

  function wirelessIcon() {
    if (!NetworkHandler.wlanDeviceEnabled)
      return "wireless-disabled-symbolic"
    // The backend reports an empty status for a working connection.
    const network = NetworkHandler.currentWlanNetwork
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

  function batteryIcon() {
    const level = battery.percentage
    const step = level < 10 ? "000" : level < 30 ? "020" : level < 50 ? "040"
               : level < 70 ? "060" : level < 90 ? "080" : "100"
    return "battery-" + step + (BatteryHandler.is_charging ? "-plugged" : "")
         + "-symbolic"
  }

  height: metrics.itemHeight

  PluginCell {
    metrics: root.metrics
    iconName: root.volumeIcon()
    tipText: root.defaultSink
      ? qsTr("Volume %1").arg((root.defaultSink.muted ? 0 : root.defaultSink.volume) + "%")
      : qsTr("No output device")
  }

  PluginCell {
    visible: NetworkHandler.showWlanIcon
    metrics: root.metrics
    iconName: root.wirelessIcon()
    tipText: NetworkHandler.currentWlanNetwork && NetworkHandler.currentWlanNetwork.ssid
      ? NetworkHandler.currentWlanNetwork.ssid : qsTr("Not connected")
  }

  PluginCell {
    visible: NetworkHandler.showEthernetIcon
    metrics: root.metrics
    iconName: NetworkHandler.ethernetIcon === "cancel" ? "network-offline-symbolic"
                                                       : "network-wired-symbolic"
    tipText: NetworkHandler.ethernetIcon === "cancel" ? qsTr("Not connected")
                                                      : qsTr("Wired connection")
  }

  PluginCell {
    visible: root.battery !== null
    metrics: root.metrics
    iconName: root.battery ? root.batteryIcon() : ""
    label: root.battery ? root.battery.percentage + "%" : ""
    tipText: root.battery && BatteryHandler.is_charging ? qsTr("Charging")
                                                        : qsTr("On battery")
  }

  PluginCell {
    visible: BluetoothHandler.adapters.length > 0
    metrics: root.metrics
    glyph: BluetoothGlyph {
      on: BluetoothHandler.bluetoothEnabled
    }
    tipText: BluetoothHandler.bluetoothEnabled ? qsTr("Bluetooth on")
                                               : qsTr("Bluetooth off")
  }

  PluginCell {
    metrics: root.metrics
    iconName: "notification-symbolic"
    // The original bell is drawn a size smaller than a full 16px icon.
    iconSize: 12
    tipText: qsTr("Notification Center")
    onClicked: DockActions.showNotifications()
  }

  // qmllint enable unqualified
}
