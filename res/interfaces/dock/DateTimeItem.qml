// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// The clock. Efficient mode prints the time over the date; fashion mode
// shows the round clock face of the original dock.
Item {
  id: root

  required property DockMetrics metrics

  property date now: new Date()
  readonly property string timeText: Qt.formatTime(now, "hh:mm")
  readonly property string dateText: Qt.formatDate(now, "yyyy/MM/dd")
  // The small dock is too short for two lines.
  readonly property bool singleLine: metrics.iconSize <= 30

  // Whole pixels: a fractional width would shift every item after it off
  // the pixel grid and blur the 1px lines of the symbolic icons.
  implicitWidth: metrics.fashion ? metrics.itemWidth
                                 : Math.ceil(textBlock.implicitWidth) + 20
  implicitHeight: metrics.itemHeight

  Timer {
    // Wake up on the next minute boundary, then every minute.
    interval: (60 - root.now.getSeconds()) * 1000
    running: true
    repeat: true
    onTriggered: root.now = new Date()
  }

  // Efficient mode.
  Rectangle {
    visible: !root.metrics.fashion && area.containsMouse
    anchors.centerIn: parent
    width: parent.width
    height: textBlock.fontHeight + 10
    radius: 6
    color: root.metrics.pluginHoverFill
  }

  Text {
    id: textBlock
    readonly property real fontHeight: fontMetrics.height
    visible: !root.metrics.fashion
    anchors.centerIn: parent
    horizontalAlignment: Text.AlignHCenter
    color: root.metrics.text
    // The original enlarges the system font by up to two points.
    font.pointSize: Qt.application.font.pointSize + 2
    text: root.singleLine ? root.dateText + " " + root.timeText
                          : root.timeText + "\n" + root.dateText
    lineHeight: 0.95

    FontMetrics {
      id: fontMetrics
      font: textBlock.font
    }
  }

  // Fashion mode: an orange-rimmed white dial with big hours and small
  // minutes.
  Item {
    id: dial
    visible: root.metrics.fashion
    readonly property real size: Math.min(root.width, root.height) * 0.8
    anchors.centerIn: parent
    width: size
    height: size

    Rectangle {
      anchors.centerIn: parent
      anchors.verticalCenterOffset: dial.size / 48
      width: dial.size * 42 / 48
      height: width
      radius: width / 2
      color: Qt.rgba(0, 0, 0, 0.2)
    }
    Rectangle {
      anchors.centerIn: parent
      width: dial.size * 42 / 48
      height: width
      radius: width / 2
      color: "#f9af15"
    }
    Rectangle {
      anchors.centerIn: parent
      width: dial.size * 37 / 48
      height: width
      radius: width / 2
      color: "white"
    }

    Row {
      anchors.centerIn: parent
      spacing: 1

      Text {
        text: Qt.formatTime(root.now, "hh")
        color: "#002422"
        font.pixelSize: dial.size / 2.5
        font.weight: Font.Medium
      }
      Text {
        text: Qt.formatTime(root.now, "mm")
        color: "#002422"
        font.pixelSize: dial.size / 5
        font.weight: Font.Medium
      }
    }
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: Qt.formatDate(root.now, Qt.locale().dateFormat(Locale.LongFormat))
    acceptedButtons: Qt.NoButton
  }
}
