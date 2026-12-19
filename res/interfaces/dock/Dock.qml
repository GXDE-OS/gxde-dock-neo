// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// The dock window. Efficient mode spans the screen: launcher and apps on the
// left, tray and clock on the right. Fashion mode is a centred panel with
// rounded top corners that holds everything in one row.
Window {
  id: root

  // DockWindow.place() shows the window once it knows its size.
  visible: false
  color: "transparent"
  title: "gxde-dock"

  DockMetrics {
    id: dockMetrics
    // qmllint disable unqualified
    fashion: DockSettings.fashionMode
    iconSize: DockSettings.iconSize
    opacity: DockSettings.opacity
    // qmllint enable unqualified
  }

  readonly property rect screenGeometry: DockWindow.screenGeometry // qmllint disable unqualified
  readonly property int panelHeight: dockMetrics.itemHeight
  readonly property int panelWidth: dockMetrics.fashion
    ? Math.min(fashionRow.implicitWidth + 2 * dockMetrics.panelMargin,
               screenGeometry.width - 2 * dockMetrics.fashionScreenPadding)
    : screenGeometry.width

  onPanelWidthChanged: placeTimer.restart()
  onPanelHeightChanged: placeTimer.restart()
  Component.onCompleted: {
    DockWindow.attach(root) // qmllint disable unqualified
    placeTimer.restart()
  }

  // Coalesces the size changes of one model update into one resize.
  Timer {
    id: placeTimer
    interval: 0
    onTriggered: {
      if (root.panelWidth <= 0)
        return
      DockWindow.place(root.panelWidth, root.panelHeight) // qmllint disable unqualified
      root.updateBlur()
    }
  }

  function updateBlur() {
    if (Gx.WindowEffects.isBlurSupported())
      Gx.WindowEffects.setBlurBehind(root, Qt.rect(0, 0, panelWidth, panelHeight),
                                     dockMetrics.fashion ? dockMetrics.fashionRadius : 0)
  }

  // Panel background. The fashion panel rounds only its top corners.
  Rectangle {
    anchors.fill: parent
    radius: dockMetrics.fashion ? dockMetrics.fashionRadius : 0
    color: dockMetrics.panelColor

    Rectangle {
      visible: dockMetrics.fashion
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: parent.radius
      color: dockMetrics.panelColor
    }
  }

  // Right click on the empty panel.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.RightButton
    onClicked: dockMenu.popup()
  }

  Component {
    id: appDelegate
    AppItem {
      metrics: dockMetrics
      taskModel: TaskModel // qmllint disable unqualified
    }
  }

  // Efficient mode.
  Row {
    visible: !dockMetrics.fashion
    anchors.left: parent.left
    anchors.leftMargin: dockMetrics.panelMargin
    height: parent.height

    LauncherItem { metrics: dockMetrics }
    Repeater {
      model: dockMetrics.fashion ? null : TaskModel // qmllint disable unqualified
      delegate: appDelegate
    }
  }

  Row {
    visible: !dockMetrics.fashion
    anchors.right: parent.right
    height: parent.height

    TrayArea { metrics: dockMetrics }
    DateTimeItem { metrics: dockMetrics }
    ShowDesktopItem {
      metrics: dockMetrics
      height: parent.height
    }
  }

  // Fashion mode.
  Row {
    id: fashionRow
    visible: dockMetrics.fashion
    anchors.horizontalCenter: parent.horizontalCenter
    height: parent.height

    LauncherItem { metrics: dockMetrics }
    Repeater {
      model: dockMetrics.fashion ? TaskModel : null // qmllint disable unqualified
      delegate: appDelegate
    }
    TrayArea { metrics: dockMetrics }
    DateTimeItem { metrics: dockMetrics }
  }

  Gx.Menu {
    id: dockMenu

    Gx.Menu {
      title: qsTr("Mode")
      ChoiceMenuItem {
        text: qsTr("Fashion Mode")
        selected: dockMetrics.fashion
        onTriggered: DockSettings.fashionMode = true // qmllint disable unqualified
      }
      ChoiceMenuItem {
        text: qsTr("Efficient Mode")
        selected: !dockMetrics.fashion
        onTriggered: DockSettings.fashionMode = false // qmllint disable unqualified
      }
    }

    Gx.Menu {
      title: qsTr("Size")
      // The three sizes of the original dock.
      ChoiceMenuItem {
        text: qsTr("Large")
        selected: dockMetrics.iconSize === 48
        onTriggered: DockSettings.iconSize = 48 // qmllint disable unqualified
      }
      ChoiceMenuItem {
        text: qsTr("Medium")
        selected: dockMetrics.iconSize === 36
        onTriggered: DockSettings.iconSize = 36 // qmllint disable unqualified
      }
      ChoiceMenuItem {
        text: qsTr("Small")
        selected: dockMetrics.iconSize === 30
        onTriggered: DockSettings.iconSize = 30 // qmllint disable unqualified
      }
    }
  }
}
