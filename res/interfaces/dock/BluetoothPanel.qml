// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The Bluetooth panel: the adapter's switch, the paired devices, the others
// in range, and a way to the settings, laid out as the original dock's.
Item {
  id: root

  required property DockMetrics metrics

  // Something was opened elsewhere: the panel can close.
  signal done()

  // qmllint disable unqualified
  readonly property bool powered: BluetoothHandler.bluetoothEnabled
  readonly property var adapter: {
    for (const entry of BluetoothHandler.adapters) {
      if (entry.path === BluetoothHandler.selectedAdapterPath)
        return entry
    }
    return null
  }
  readonly property var devices: BluetoothHandler.devices
  // qmllint enable unqualified

  readonly property color highlight: "#024cca"
  readonly property int spacing: 10
  readonly property int itemHeight: 36
  readonly property int maxContentHeight: 480

  // Connected ones first, then the order the backend gives.
  function section(paired) {
    const list = []
    for (const device of devices) {
      if (device.paired === paired)
        list.push(device)
    }
    const rank = (device) => device.state === "connected" ? 2
                           : device.state === "connecting" ? 1 : 0
    return list.sort((a, b) => rank(b) - rank(a))
  }

  function deviceIcon(device) {
    const icon = device.bluezIcon || ""
    const name = icon.startsWith("audio-head") ? icon
               : icon === "audio-card" ? "audio-speakers"
               : icon === "" ? "bluetooth" : icon
    return name + "-symbolic|bluetooth-active-symbolic|bluetooth-symbolic"
  }

  readonly property var pairedDevices: section(true)
  readonly property var otherDevices: section(false)

  implicitWidth: 330
  implicitHeight: Math.min(content.implicitHeight, maxContentHeight) + 2 * spacing

  // A rounded row: an icon, a text, and a tick or an arrow at the right.
  component ListItem: Item {
    id: item
    property string iconName
    property string text
    property string status
    property bool selected: false
    property bool arrow: false
    readonly property bool highlighted: itemArea.containsMouse
    signal clicked()

    width: content.width
    height: root.itemHeight

    Rectangle {
      anchors.fill: parent
      radius: 8
      color: item.highlighted ? root.highlight : Qt.rgba(1, 1, 1, 0.05)
    }
    Image {
      id: itemIcon
      visible: item.iconName !== ""
      x: 10
      anchors.verticalCenter: parent.verticalCenter
      width: 16
      height: 16
      sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
      source: item.iconName === "" ? "" : "image://icon/" + item.iconName
    }
    Text {
      id: itemText
      x: item.iconName === "" ? 10 : 36
      width: (statusText.visible ? statusText.x - 6 : trailing.visible ? trailing.x - 6
                                                                       : parent.width - 10) - x
      anchors.verticalCenter: parent.verticalCenter
      text: item.text
      color: "white"
      font.pixelSize: 14
      elide: Text.ElideRight
    }
    Text {
      id: statusText
      visible: item.status !== ""
      x: (trailing.visible ? trailing.x - 6 : parent.width - 10) - width
      width: Math.min(Math.ceil(implicitWidth), (parent.width - 46) / 2)
      anchors.verticalCenter: parent.verticalCenter
      text: item.status
      color: Qt.rgba(1, 1, 1, 0.6)
      font.pixelSize: 12
      elide: Text.ElideRight
    }
    Shape {
      id: trailing
      visible: item.selected || item.arrow
      x: parent.width - 10 - width
      anchors.verticalCenter: parent.verticalCenter
      width: 16
      height: 16
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: "white"
        strokeWidth: 1.5
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        // A tick, or a dashed arrow to the right.
        startX: item.arrow ? 2 : 2.5
        startY: item.arrow ? 8 : 8.5
        PathLine { x: item.arrow ? 3.5 : 6; y: item.arrow ? 8 : 12 }
        PathMove { x: item.arrow ? 6 : 6; y: item.arrow ? 8 : 12 }
        PathLine { x: item.arrow ? 13.5 : 13.5; y: item.arrow ? 8 : 4 }
        PathMove { x: item.arrow ? 10.5 : 13.5; y: item.arrow ? 5 : 4 }
        PathLine { x: item.arrow ? 13.5 : 13.5; y: item.arrow ? 8 : 4 }
        PathLine { x: item.arrow ? 10.5 : 13.5; y: item.arrow ? 11 : 4 }
      }
    }
    MouseArea {
      id: itemArea
      anchors.fill: parent
      hoverEnabled: true
      onClicked: item.clicked()
    }
  }

  component SectionLabel: Text {
    width: content.width
    height: 20
    topPadding: 6
    leftPadding: 10
    rightPadding: 10
    color: Qt.rgba(1, 1, 1, 0.6)
    elide: Text.ElideRight
  }

  Flickable {
    id: list
    x: root.spacing
    y: root.spacing
    width: root.width - 2 * root.spacing
    height: root.height - 2 * root.spacing
    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    Column {
      id: content
      width: list.width
      spacing: root.spacing

      // The adapter's name and switch.
      Item {
        visible: root.adapter !== null
        width: content.width
        height: root.itemHeight

        Text {
          x: 10
          width: adapterSwitch.x - 10 - x
          anchors.verticalCenter: parent.verticalCenter
          text: root.adapter && root.adapter.name ? root.adapter.name : qsTr("Bluetooth")
          color: Qt.rgba(1, 1, 1, 0.7)
          font.pixelSize: 11
          font.weight: Font.Medium
          elide: Text.ElideRight
        }
        PanelSwitch {
          id: adapterSwitch
          x: parent.width - 10 - width
          anchors.verticalCenter: parent.verticalCenter
          width: 40
          height: 22
          knobInset: 2
          onColor: root.highlight
          checked: root.powered
          onToggled: (on) => BluetoothHandler.setEnabled(on) // qmllint disable unqualified
        }
      }

      SectionLabel {
        visible: root.powered && root.pairedDevices.length > 0
        text: qsTr("My Devices")
      }
      Repeater {
        model: root.powered ? root.pairedDevices : []
        ListItem {
          required property var modelData
          iconName: root.deviceIcon(modelData)
          text: modelData.name
          selected: modelData.state === "connected"
          status: modelData.state === "connecting" ? qsTr("Connecting...") : ""
          onClicked: {
            // qmllint disable unqualified
            if (modelData.state === "connected")
              BluetoothHandler.disconnectDevice(modelData.address)
            else if (modelData.state !== "connecting")
              BluetoothHandler.connectDevice(modelData.address)
            // qmllint enable unqualified
          }
        }
      }

      SectionLabel {
        visible: root.powered && root.otherDevices.length > 0
        text: qsTr("Other Devices")
      }
      Repeater {
        model: root.powered ? root.otherDevices : []
        ListItem {
          required property var modelData
          iconName: root.deviceIcon(modelData)
          text: modelData.name
          status: modelData.state === "connecting" ? qsTr("Connecting...") : ""
          onClicked: {
            if (modelData.state !== "connecting")
              BluetoothHandler.connectDevice(modelData.address) // qmllint disable unqualified
          }
        }
      }

      ListItem {
        text: qsTr("Bluetooth settings")
        arrow: true
        onClicked: {
          DockActions.showControlCenterModule("bluetooth") // qmllint disable unqualified
          root.done()
        }
      }
    }
  }
}
