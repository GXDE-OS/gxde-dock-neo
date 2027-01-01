// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The Wi-Fi panel: the device's switch and the networks in range, the one
// in use first, laid out as the original dock's.
Item {
  id: root

  required property DockMetrics metrics

  // qmllint disable unqualified
  readonly property bool enabled_: NetworkHandler.wlanDeviceEnabled
  readonly property var current: NetworkHandler.currentWlanNetwork
  readonly property bool hasCurrent: current !== undefined && current !== null
                                     && current.ssid !== undefined && current.ssid !== ""
  // The one in use, then the others; other access points of the network
  // in use are not listed again.
  readonly property var networks: enabled_
    ? (hasCurrent ? [current] : []).concat(NetworkHandler.availableWlanNetworks.filter(
        (network) => !hasCurrent || network.ssid !== current.ssid)) : []
  // qmllint enable unqualified

  readonly property int rowHeight: 30
  readonly property int maxListHeight: 300
  // The network asking for a password, by access point.
  property string passwordAp: ""

  function secured(network) {
    return network.security !== undefined && network.security !== "None"
        && network.security !== "Opportunistic Wireless Encryption"
  }

  // Asked when the panel opens, as the original does.
  function refresh() {
    if (enabled_) {
      NetworkHandler.requestWlanScan() // qmllint disable unqualified
      spin.restart()
    }
  }

  implicitWidth: 300
  implicitHeight: rowHeight + (networks.length > 0 ? list.height : 0)

  Connections {
    target: NetworkHandler // qmllint disable unqualified
    function onPasswordRequired(ssid, apPath, category) {
      if (category === "wpa_personal") {
        root.passwordAp = apPath
      } else {
        // WEP and enterprise networks need more than a password.
        NetworkHandler.openSystemNetworkManager() // qmllint disable unqualified
      }
    }
  }

  // The device's name, the rescan button and the switch.
  Text {
    x: 20
    y: Math.round((root.rowHeight - implicitHeight) / 2)
    text: qsTr("Wireless Network")
    color: root.metrics.text
  }

  Item {
    id: rescan
    visible: root.enabled_
    x: 233
    y: 7
    width: 16
    height: 16

    Image {
      anchors.fill: parent
      opacity: rescanArea.containsMouse ? 0.85 : 0.6
      sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
      source: "image://icon/view-refresh-symbolic"
      RotationAnimation on rotation {
        id: spin
        running: false
        from: 0
        to: 360
        duration: 800
        loops: 1
      }
    }
    MouseArea {
      id: rescanArea
      anchors.fill: parent
      hoverEnabled: true
      onClicked: root.refresh()
    }
  }

  PanelSwitch {
    x: 259
    y: 5
    width: 36
    height: 20
    checked: root.enabled_
    onToggled: (on) => NetworkHandler.setWlanDeviceEnabled(on) // qmllint disable unqualified
  }

  // A small padlock, for secured networks.
  component Padlock: Shape {
    width: 16
    height: 16
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: "white"
      strokeWidth: 1
      fillColor: "transparent"
      capStyle: ShapePath.FlatCap
      // The shackle, then the body.
      startX: 6.5; startY: 7.5
      PathLine { x: 6.5; y: 5.5 }
      PathArc { x: 9.5; y: 5.5; radiusX: 1.5; radiusY: 1.5 }
      PathLine { x: 9.5; y: 7.5 }
      PathMove { x: 4.5; y: 7.5 }
      PathLine { x: 11.5; y: 7.5 }
      PathLine { x: 11.5; y: 11.5 }
      PathLine { x: 4.5; y: 11.5 }
      PathLine { x: 4.5; y: 7.5 }
    }
  }

  // The mark of the network in use: a tick in a light disc, or a cross to
  // disconnect while the row is hovered.
  component ActiveMark: Item {
    id: mark
    property bool cross: false
    width: 16
    height: 16

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: mark.cross ? Qt.rgba(1, 1, 1, 0.9) : Qt.rgba(1, 1, 1, 0.8)
    }
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: "#555555"
        strokeWidth: 1.3
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        startX: mark.cross ? 5.5 : 4.5
        startY: mark.cross ? 5.5 : 8.2
        PathLine { x: mark.cross ? 10.5 : 7; y: mark.cross ? 10.5 : 10.7 }
        PathMove { x: mark.cross ? 10.5 : 7; y: mark.cross ? 5.5 : 10.7 }
        PathLine { x: mark.cross ? 5.5 : 11.5; y: mark.cross ? 10.5 : 5.5 }
      }
    }
  }

  Flickable {
    id: list
    y: root.rowHeight
    width: root.width
    height: Math.min(content.height, root.maxListHeight)
    contentHeight: content.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    Column {
      id: content
      width: list.width

      Repeater {
        model: root.networks

        Item {
          id: row
          required property var modelData
          required property int index
          readonly property bool active: index === 0 && root.hasCurrent
          readonly property bool connecting: modelData.status === "connecting"
                                             || modelData.status === "pending_auth"
          readonly property bool askingPassword: root.passwordAp !== ""
                                                 && root.passwordAp === modelData.apPath
          width: content.width
          height: root.rowHeight + (askingPassword ? 34 : 0)

          // The row's own box: a faint line above it, and a fill on hover.
          Rectangle {
            x: 2
            width: parent.width - 4
            height: parent.height
            radius: 4
            color: rowArea.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
          }
          Rectangle {
            x: 2
            width: parent.width - 4
            height: 1
            color: Qt.rgba(1, 1, 1, 0.05)
          }

          MouseArea {
            id: rowArea
            width: parent.width
            height: root.rowHeight
            hoverEnabled: true
            onClicked: {
              if (row.active || row.connecting)
                return
              root.passwordAp = ""
              NetworkHandler.connectWlan(row.modelData.apPath, "") // qmllint disable unqualified
            }
          }

          Padlock {
            visible: root.secured(row.modelData)
            x: 17
            y: 7
          }
          Image {
            x: 38
            y: 7
            width: 16
            height: 16
            sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            source: {
              const strength = row.modelData.strength
              const step = strength >= 100 ? 80 : strength < 20 ? 0 : Math.floor(strength / 20) * 20
              return "image://icon/wireless-" + step + "-symbolic"
            }
          }
          Text {
            x: 64
            width: 262 - x - 4
            y: Math.round((root.rowHeight - implicitHeight) / 2)
            text: row.modelData.ssid
            color: root.metrics.text
            elide: Text.ElideRight
          }

          ActiveMark {
            visible: row.active && !row.connecting
            cross: rowArea.containsMouse || markArea.containsMouse
            x: 262
            y: 7

            MouseArea {
              id: markArea
              anchors.fill: parent
              hoverEnabled: true
              onClicked: NetworkHandler.disconnectWlan(row.modelData.devicePath) // qmllint disable unqualified
            }
          }
          Image {
            visible: row.connecting
            x: 262
            y: 7
            width: 16
            height: 16
            opacity: 0.7
            sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            source: "image://icon/view-refresh-symbolic"
            RotationAnimation on rotation {
              running: row.connecting && row.visible
              from: 0
              to: 360
              duration: 1000
              loops: Animation.Infinite
            }
          }

          // The password of a network with none saved yet.
          Rectangle {
            visible: row.askingPassword
            x: 64
            y: root.rowHeight
            width: parent.width - x - 20
            height: 26
            radius: 4
            color: Qt.rgba(1, 1, 1, 0.08)
            border.color: password.activeFocus ? "#2ca7f8" : Qt.rgba(1, 1, 1, 0.15)

            TextInput {
              id: password
              anchors.fill: parent
              leftPadding: 6
              rightPadding: 6
              verticalAlignment: TextInput.AlignVCenter
              color: root.metrics.text
              selectionColor: "#2ca7f8"
              echoMode: TextInput.Password
              clip: true
              onVisibleChanged: {
                text = ""
                if (visible)
                  forceActiveFocus()
              }
              onAccepted: {
                if (text === "")
                  return
                NetworkHandler.connectWlan(row.modelData.apPath, text) // qmllint disable unqualified
                root.passwordAp = ""
              }
              Keys.onEscapePressed: root.passwordAp = ""

              Text {
                visible: password.text === ""
                x: password.leftPadding
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Password")
                color: Qt.rgba(1, 1, 1, 0.4)
              }
            }
          }
        }
      }
    }
  }
}
