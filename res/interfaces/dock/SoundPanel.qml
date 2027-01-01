// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The volume panel: the output's volume and mute, each app's volume, and
// the choice of output device, laid out as the original dock's.
Item {
  id: root

  required property DockMetrics metrics
  // The default output, as StatusArea finds it.
  property var sink: null

  // qmllint disable unqualified
  readonly property var apps: VolumeHandler.sinkInputs
  readonly property var sinks: VolumeHandler.sinks
  // qmllint enable unqualified

  // The original's slider ends at 150%.
  readonly property int maxVolume: 150
  readonly property int edge: 9

  function volumeIcon(volume, muted) {
    if (muted)
      return "audio-volume-muted-symbolic"
    if (volume * 3 >= 200)
      return "audio-volume-high-symbolic"
    if (volume * 3 >= 100)
      return "audio-volume-medium-symbolic"
    return "audio-volume-low-symbolic"
  }

  implicitWidth: 200
  implicitHeight: body.implicitHeight + 2 * edge

  // A title, then a line to the right edge or to a text at the right.
  component SectionTitle: Item {
    id: title
    property string text
    property string trailing
    width: parent.width
    height: 12

    Text {
      id: titleText
      anchors.verticalCenter: parent.verticalCenter
      text: title.text
      color: root.metrics.text
    }
    Rectangle {
      x: Math.ceil(titleText.implicitWidth) + 10
      width: (trailingText.visible ? trailingText.x - 10 : parent.width) - x
      anchors.verticalCenter: parent.verticalCenter
      height: 1
      color: Qt.rgba(1, 1, 1, 0.1)
    }
    Text {
      id: trailingText
      visible: title.trailing !== ""
      x: parent.width - Math.ceil(implicitWidth)
      anchors.verticalCenter: parent.verticalCenter
      text: title.trailing
      color: root.metrics.text
    }
  }

  Column {
    id: body
    x: root.edge
    y: root.edge
    width: root.width - 2 * root.edge

    SectionTitle {
      text: qsTr("Device")
      trailing: root.sink ? root.sink.volume + "%" : ""
    }

    Item {
      width: parent.width
      height: 14
    }

    // The output's mute button and volume.
    Item {
      width: parent.width
      height: 24

      Image {
        x: 2
        width: 24
        height: 24
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        source: "image://icon/" + root.volumeIcon(root.sink ? root.sink.volume : 0,
                                                  !root.sink || root.sink.muted)

        MouseArea {
          anchors.fill: parent
          enabled: root.sink !== null
          onClicked: VolumeHandler.setSinkMute(root.sink.index, !root.sink.muted) // qmllint disable unqualified
        }
      }

      PanelSlider {
        x: 36
        width: parent.width - x
        anchors.verticalCenter: parent.verticalCenter
        enabled: root.sink !== null
        to: root.maxVolume
        value: root.sink ? root.sink.volume : 0
        onMoved: (value) => VolumeHandler.setSinkVolume(root.sink.index, Math.round(value)) // qmllint disable unqualified
      }
    }

    // Each app that plays sound.
    Item {
      visible: root.apps.length > 0
      width: parent.width
      height: 16
    }
    SectionTitle {
      visible: root.apps.length > 0
      text: qsTr("Application")
    }

    Repeater {
      model: root.apps

      Item {
        id: app
        required property var modelData
        required property int index
        readonly property int gap: index === 0 ? 14 : 10
        width: body.width
        height: gap + 60

        Item {
          y: app.gap
          width: parent.width
          height: 60

          Item {
            x: 2
            y: 2
            width: 24
            height: 24

            Image {
              anchors.fill: parent
              opacity: app.modelData.muted ? 0.16 : 1
              sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
              source: "image://icon/" + (app.modelData.icon_name || "application-x-executable")
            }
            Image {
              visible: app.modelData.muted
              anchors.fill: parent
              sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
              source: "image://icon/audio-volume-muted-symbolic"
            }
            MouseArea {
              anchors.fill: parent
              onClicked: VolumeHandler.setSinkInputMute(app.modelData.index, !app.modelData.muted) // qmllint disable unqualified
            }
          }

          Text {
            x: 36
            width: pct.x - 10 - x
            y: 14 - Math.round(implicitHeight / 2)
            text: app.modelData.name || ""
            color: root.metrics.text
            elide: Text.ElideRight
          }
          Text {
            id: pct
            x: parent.width - Math.ceil(implicitWidth)
            y: 14 - Math.round(implicitHeight / 2)
            text: app.modelData.volume + "%"
            color: root.metrics.text
          }

          PanelSlider {
            x: 2
            y: 36
            width: parent.width - x
            to: root.maxVolume
            value: app.modelData.volume
            onMoved: (value) => VolumeHandler.setSinkInputVolume(app.modelData.index, Math.round(value)) // qmllint disable unqualified
          }
        }
      }
    }

    // The choice of output, when there is one.
    Item {
      visible: root.sinks.length > 1
      width: parent.width
      height: 16
    }
    SectionTitle {
      visible: root.sinks.length > 1
      text: qsTr("Output Device")
    }
    Item {
      visible: root.sinks.length > 1
      width: parent.width
      height: 8
    }

    Repeater {
      model: root.sinks.length > 1 ? root.sinks : []

      Item {
        id: output
        required property var modelData
        width: body.width
        height: 28

        Rectangle {
          anchors.fill: parent
          anchors.topMargin: 1
          anchors.bottomMargin: 1
          radius: 4
          color: Qt.rgba(1, 1, 1, outputArea.containsMouse ? 0.1 : output.modelData.is_default ? 0.05 : 0)
        }
        Image {
          x: 4
          anchors.verticalCenter: parent.verticalCenter
          width: 16
          height: 16
          sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
          source: "image://icon/audio-card"
        }
        Text {
          x: 26
          width: parent.width - x - 4
          anchors.verticalCenter: parent.verticalCenter
          text: output.modelData.description || output.modelData.name
          color: output.modelData.is_default ? "#2ca7f8" : root.metrics.text
          elide: Text.ElideRight
        }
        MouseArea {
          id: outputArea
          anchors.fill: parent
          hoverEnabled: true
          onClicked: VolumeHandler.setDefaultSink(output.modelData.name) // qmllint disable unqualified
        }
      }
    }
  }
}
