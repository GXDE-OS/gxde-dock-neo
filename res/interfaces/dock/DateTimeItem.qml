// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// The clock. Efficient mode prints the time over the date; fashion mode
// shows the round clock face of the original dock.
Item {
  id: root

  required property DockMetrics metrics

  property date now: new Date()
  // The original's clock settings, shared with it.
  // qmllint disable unqualified
  readonly property bool use24Hour: {
    const group = PluginSettings.settings.datetime
    return !group || group["24HourFormat"] === undefined || group["24HourFormat"]
  }
  readonly property bool showSeconds: !metrics.fashion && PluginSettings.settings.datetime !== undefined
                                      && PluginSettings.settings.datetime.ShowSeconds === true
  // qmllint enable unqualified
  readonly property string timeText: Qt.formatTime(now, (use24Hour ? "hh:mm" : "h:mm")
                                                   + (showSeconds ? ":ss" : "")
                                                   + (use24Hour ? "" : " AP"))
  readonly property string dateText: Qt.formatDate(now, "yyyy/MM/dd")
  // The small dock is too short for two lines.
  readonly property bool singleLine: metrics.iconSize <= 30

  // Whether a line fits across a side dock.
  function fits(text) {
    return fontMetrics.advanceWidth(text) <= metrics.thickness - 2
  }
  // The lines of text. Above or below the screen the time over the date,
  // or both on one line; beside it, as the original, the time and below it
  // the date, each split where it is too wide, and on the small dock the
  // time alone.
  readonly property var lines: {
    if (!metrics.vertical)
      return singleLine ? [dateText + " " + timeText] : [timeText, dateText]
    const result = []
    if (use24Hour || fits(timeText)) {
      result.push(timeText)
    } else {
      result.push(Qt.formatTime(now, "h:mm" + (showSeconds ? ":ss" : "")))
      result.push(Qt.formatTime(now, "AP"))
    }
    if (metrics.thickness <= 55)
      return result
    if (fits(dateText)) {
      result.push(dateText)
    } else {
      result.push(Qt.formatDate(now, "yyyy"))
      result.push(Qt.formatDate(now, "/MM/dd"))
    }
    return result
  }

  // Whole pixels: a fractional width would shift every item after it off
  // the pixel grid and blur the 1px lines of the symbolic icons.
  implicitWidth: metrics.fashion ? metrics.itemWidth
               : metrics.vertical ? metrics.thickness
               : Math.ceil(textBlock.implicitWidth) + 20
  implicitHeight: metrics.fashion || !metrics.vertical ? metrics.itemHeight
                : Math.ceil(textBlock.implicitHeight) + 10

  Timer {
    // Each second, for the seconds and the tip; texts that did not change
    // are not drawn again.
    interval: 1000 - root.now.getMilliseconds()
    running: true
    repeat: true
    onTriggered: root.now = new Date()
  }

  // Efficient mode.
  Rectangle {
    visible: !root.metrics.fashion && area.containsMouse
    anchors.centerIn: parent
    width: parent.width
    height: root.metrics.vertical ? parent.height : textBlock.fontHeight + 10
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
    // Even digits, so the item keeps its width as the seconds tick.
    font.features: { "tnum": 1 }
    text: root.lines.join("\n")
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
        text: {
          const hours = root.now.getHours()
          const shown = root.use24Hour ? hours : (hours + 11) % 12 + 1
          return (shown < 10 ? "0" : "") + shown
        }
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
    tipText: Qt.locale().toString(root.now, Qt.locale().dateFormat(Locale.LongFormat))
             + Qt.formatTime(root.now, root.use24Hour ? " hh:mm:ss" : " hh:mm:ss AP")
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onLeftClicked: DockActions.showCalendar() // qmllint disable unqualified
    onRightClicked: menu.openAt(area, area.mouseX, area.mouseY)
  }

  DockMenu {
    id: menu
    onOpened: root.metrics.menuOpen = true
    onClosed: root.metrics.menuOpen = false

    // qmllint disable unqualified
    DockMenuItem {
      text: root.use24Hour ? qsTr("12 Hour Time") : qsTr("24 Hour Time")
      onTriggered: PluginSettings.setValue("datetime", "24HourFormat", !root.use24Hour)
    }
    DockMenuItem {
      // Fashion mode has no seconds. Items count as hidden until the menu
      // shows, so the height goes by the mode.
      visible: !root.metrics.fashion
      height: root.metrics.fashion ? 0 : implicitHeight
      text: root.showSeconds ? qsTr("Hide Seconds") : qsTr("Show Seconds")
      onTriggered: PluginSettings.setValue("datetime", "ShowSeconds", !root.showSeconds)
    }
    DockMenuItem {
      text: qsTr("Time Settings")
      onTriggered: DockActions.showControlCenterModule("datetime")
    }
    // qmllint enable unqualified
  }
}
