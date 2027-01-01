// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Shapes

// The clock. Efficient mode prints the time over the date; fashion mode
// shows the round clock face of the original dock.
Item {
  id: root

  required property DockMetrics metrics
  property string sortPlugin: "datetime"
  property string sortName: "pos"
  property var sortDefaults: [1, -1]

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
  implicitWidth: metrics.fashion ? metrics.cellWidth
               : metrics.vertical ? metrics.thickness
               : Math.ceil(textBlock.implicitWidth) + 20
  implicitHeight: metrics.fashion || !metrics.vertical ? metrics.cellHeight
                : Math.ceil(textBlock.implicitHeight) + 10

  readonly property bool squeezable: metrics.fashion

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

  component MeridiemMark: Shape {
    id: mark
    property bool pm: false
    property color color: "#002422"

    // Each letter as rows of cells, "#" filled.
    readonly property var letters: ({
      A: ["####", "#..#", "####", "#..#", "#..#"],
      P: ["####", "#..#", "####", "#...", "#..."],
      M: ["#####", "#.#.#", "#.#.#", "#.#.#", "#.#.#"],
    })

    readonly property string outline: {
      const cell = width / 10
      let path = ""
      let left = 0
      for (const name of [pm ? "P" : "A", "M"]) {
        const rows = letters[name]
        for (let row = 0; row < rows.length; ++row) {
          for (let col = 0; col < rows[row].length; ++col) {
            if (rows[row][col] !== "#")
              continue
            const x = (left + col) * cell
            const y = row * height / 5
            path += "M " + x + " " + y + " h " + cell + " v " + height / 5
                  + " h " + (-cell) + " Z "
          }
        }
        left += rows[0].length + 1
      }
      return path
    }

    ShapePath {
      fillColor: mark.color
      strokeColor: "transparent"
      strokeWidth: 0
      PathSvg { path: mark.outline }
    }
  }

  Item {
    id: dial
    visible: root.metrics.fashion
    readonly property int size: Math.floor(Math.min(root.width, root.height) * 0.8)
    readonly property int hourHeight: Math.floor(size / 2.5)
    readonly property int hourWidth: Math.floor(hourHeight * 8 / 18)
    readonly property int minuteHeight: Math.floor(hourHeight / 2)
    readonly property int minuteWidth: Math.floor(minuteHeight * 5 / 9)
    readonly property int hourX: Math.floor(size / 2) - hourWidth * 2 + 1
    readonly property int hourY: Math.floor(size / 2) - Math.floor(hourHeight / 2)
    readonly property int minuteX: hourX + (hourWidth + 1) * 2 + 1
    readonly property int minuteY: root.use24Hour ? hourY + minuteHeight : hourY + 1
    readonly property int markWidth: (minuteWidth * 2 + 2) & ~1
    readonly property string digits: {
      const hours = root.now.getHours()
      const shown = root.use24Hour ? hours : (hours + 11) % 12 + 1
      return (shown < 10 ? "0" : "") + shown + Qt.formatTime(root.now, "mm")
    }
    x: Math.round((root.width - size) / 2)
    y: Math.round((root.height - size) / 2)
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

    Repeater {
      model: 4
      SegmentDigit {
        required property int index
        readonly property bool hour: index < 2
        digit: Number(dial.digits[index])
        x: hour ? dial.hourX + index * (dial.hourWidth + 1)
                : dial.minuteX + (index - 2) * (dial.minuteWidth + 1)
        y: hour ? dial.hourY : dial.minuteY
        width: hour ? dial.hourWidth : dial.minuteWidth
        height: hour ? dial.hourHeight : dial.minuteHeight
      }
    }

    MeridiemMark {
      visible: !root.use24Hour
      pm: root.now.getHours() > 11
      opacity: 0.4
      x: dial.minuteX
      y: dial.hourY + dial.hourHeight - height
      width: dial.markWidth
      height: dial.markWidth / 2
    }
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: Qt.locale().toString(root.now, Qt.locale().dateFormat(Locale.LongFormat))
             + Qt.formatTime(root.now, root.use24Hour ? " hh:mm:ss" : " hh:mm:ss AP")
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    dragItem: root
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
