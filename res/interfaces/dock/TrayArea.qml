// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// StatusNotifierItem icons, from the TrayHandler model.
Row {
  id: root

  required property DockMetrics metrics

  height: metrics.itemHeight

  Repeater {
    model: TrayHandler // qmllint disable unqualified

    delegate: Item {
      id: trayItem

      required property string service
      required property string tooltip
      required property bool is_visible
      required property bool needs_attention
      required property int icon_revision
      required property int icon_key

      visible: is_visible
      width: visible ? root.metrics.pluginIconSize + 8 : 0
      height: root.height

      Rectangle {
        visible: area.containsMouse
        anchors.centerIn: parent
        width: parent.width
        height: width
        radius: 6
        color: root.metrics.pluginHoverFill
      }

      Image {
        anchors.centerIn: parent
        width: root.metrics.pluginIconSize
        height: width
        sourceSize: Qt.size(width * Screen.devicePixelRatio,
                            height * Screen.devicePixelRatio)
        source: trayItem.icon_key >= 0
          ? "image://trayicon/" + trayItem.icon_key + "/" + trayItem.icon_revision
          : ""
        cache: false
        smooth: true
        opacity: trayItem.needs_attention ? blink : 1
        property real blink: 1
        SequentialAnimation on blink {
          running: trayItem.needs_attention
          loops: Animation.Infinite
          NumberAnimation { to: 0.3; duration: 600 }
          NumberAnimation { to: 1; duration: 600 }
        }
      }

      DockItemArea {
        id: area
        anchors.fill: parent
        metrics: root.metrics
        tipText: trayItem.tooltip

        function globalPoint() {
          return mapToGlobal(mouseX, mouseY)
        }
        onLeftClicked: {
          const p = globalPoint()
          TrayHandler.activate(trayItem.service, p.x, p.y) // qmllint disable unqualified
        }
        onMiddleClicked: {
          const p = globalPoint()
          TrayHandler.secondaryActivate(trayItem.service, p.x, p.y) // qmllint disable unqualified
        }
        onRightClicked: {
          const p = globalPoint()
          TrayHandler.contextMenu(trayItem.service, p.x, p.y) // qmllint disable unqualified
        }
        onWheel: (wheel) => TrayHandler.scroll(trayItem.service, wheel.angleDelta.y) // qmllint disable unqualified
      }
    }
  }
}
