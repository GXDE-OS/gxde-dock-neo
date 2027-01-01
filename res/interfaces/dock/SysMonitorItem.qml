// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The monitor plugin: processor and memory use and the network speeds as
// two lines of monospace figures, with more of them in its tip and in the
// popup a click opens.
Item {
  id: root

  required property DockMetrics metrics
  property string sortPlugin: "sys_monitor"
  property string sortName: "pos_sys_monitor"
  property var sortDefaults: [4, 6]

  // qmllint disable unqualified
  readonly property var settings: PluginSettings.settings["sys_monitor"] || ({})
  // qmllint enable unqualified
  // What the two lines show: 1 processor and memory, 2 the network speeds,
  // 3 both, 4 both with temperature and battery; as the original keeps it.
  readonly property int content: settings.efficient !== undefined ? settings.efficient : 3
  readonly property int lineHeight: settings.lineHeight !== undefined ? settings.lineHeight : 100
  readonly property string fontFamily: "Noto Mono"
  // A dock this low gets smaller figures.
  readonly property bool small: metrics.itemHeight <= 40

  // Sizes as the original writes them: three characters, in K at least.
  function human(bytes) {
    let size = bytes
    let unit = 0
    while (size > 999) {
      size /= 1024
      ++unit
    }
    if (unit === 0) {
      size /= 1024
      unit = 1
    }
    const units = ["B", "K", "M", "G", "T", "P"]
    const figure = size < 0.1 ? "  0"
                 : size <= 9 ? size.toFixed(1)
                 : size <= 99 ? " " + size.toFixed(0)
                 : size.toFixed(0)
    return figure + units[unit]
  }

  function percent(value) {
    return (value <= 9 ? " " : "") + value + "%"
  }

  // qmllint disable unqualified
  function itemText() {
    const cpu = percent(SystemStats.cpu)
    const memory = percent(SystemStats.memory)
    const up = human(SystemStats.upRate)
    const down = human(SystemStats.downRate)
    switch (content) {
    case 1:
      return "CPU:" + cpu + "\nMEM:" + memory
    case 2:
      return "↑" + up + "/S\n↓" + down + "/S"
    case 4:
      return "CPU:" + cpu + "↑" + up + "/S Tem:" + SystemStats.cpuTemperature.toFixed(1) + "°C\n"
           + "MEM:" + memory + "↓" + down + "/S Bat:" + SystemStats.batteryWatts.toFixed(1) + "W"
    default:
      return "CPU:" + cpu + "↑" + up + "/S\nMEM:" + memory + "↓" + down + "/S"
    }
  }

  function detailText() {
    return "MEM: " + human(SystemStats.memoryUsed) + "/" + human(SystemStats.memoryTotal)
         + "=" + percent(SystemStats.memory) + "\n"
         + "SWAP:" + human(SystemStats.swapUsed) + "/" + human(SystemStats.swapTotal)
         + "=" + percent(SystemStats.swap) + "\n"
         + "UP:  " + human(SystemStats.upTotal) + " " + human(SystemStats.upRate) + "/S\n"
         + "DOWN:" + human(SystemStats.downTotal) + " " + human(SystemStats.downRate) + "/S"
  }

  function tipText() {
    return detailText() + "\n"
         + "BATTERY:" + SystemStats.batteryWatts.toFixed(2) + "W\n"
         + "CPU Temp:" + SystemStats.cpuTemperature.toFixed(2) + "°C"
  }
  // qmllint enable unqualified

  // Beside a side dock the figures are as wide as the dock, made smaller
  // when they would not fit.
  readonly property int margin: small ? 2 : 5
  implicitWidth: metrics.vertical ? metrics.thickness
                                  : Math.ceil(label.implicitWidth) + 2 * margin
  implicitHeight: metrics.vertical ? Math.ceil(label.implicitHeight * label.scale) + 10
                                   : metrics.itemHeight

  Text {
    id: label
    x: root.metrics.vertical ? Math.round((root.metrics.thickness - width) / 2) : root.margin
    anchors.verticalCenter: parent.verticalCenter
    scale: root.metrics.vertical
           ? Math.min(1, (root.metrics.thickness - 4) / Math.max(1, implicitWidth)) : 1
    text: root.itemText()
    color: root.metrics.text
    font.family: root.fontFamily
    font.pixelSize: root.small ? 8 : 12
    lineHeight: root.lineHeight / 100
  }

  DockItemArea {
    id: area
    anchors.fill: parent
    metrics: root.metrics
    tipText: root.tipText()
    tipFontFamily: root.fontFamily
    tipEnabled: !panel.opened
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    dragItem: root
    onLeftClicked: panel.toggle(root)
    onRightClicked: menu.openAt(area, area.mouseX, area.mouseY)
  }

  PluginPanel {
    id: panel
    metrics: root.metrics
    Text {
      padding: 4
      text: root.detailText()
      color: root.metrics.text
      font.family: root.fontFamily
    }
  }

  DockMenu {
    id: menu
    onOpened: root.metrics.menuOpen = true
    onClosed: root.metrics.menuOpen = false
    // qmllint disable unqualified
    DockMenuItem {
      text: qsTr("Refresh")
      onTriggered: SystemStats.refresh()
    }
    DockMenuItem {
      text: qsTr("Open System Monitor")
      onTriggered: DockActions.openSystemMonitor()
    }
    DockMenu {
      title: qsTr("Settings")
      Repeater {
        model: [
          { value: 2, text: qsTr("Network speed only") },
          { value: 1, text: qsTr("Processor and memory only") },
          { value: 3, text: qsTr("Processor, memory and network speed") },
          { value: 4, text: qsTr("Processor, memory, network speed, battery and temperature") },
        ]
        ChoiceMenuItem {
          required property var modelData
          text: modelData.text
          selected: root.content === modelData.value
          onTriggered: PluginSettings.setValue("sys_monitor", "efficient", modelData.value)
        }
      }
      DockMenuSeparator {}
      DockMenu {
        title: qsTr("Line height")
        Repeater {
          model: [70, 80, 90, 100, 110, 120, 150]
          ChoiceMenuItem {
            required property int modelData
            text: modelData + "%"
            selected: root.lineHeight === modelData
            onTriggered: PluginSettings.setValue("sys_monitor", "lineHeight", modelData)
          }
        }
      }
    }
    // qmllint enable unqualified
  }
}
