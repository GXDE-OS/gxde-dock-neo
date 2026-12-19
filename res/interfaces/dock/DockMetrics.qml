// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// Every size and colour of the dock, derived from the icon size and the mode
// the way the original gxde-dock derives them.
QtObject {
  required property bool fashion
  required property int iconSize
  required property real opacity

  // Item cells. Efficient: a wide 1.2x-tall cell; fashion: a taller,
  // nearly square cell.
  readonly property int itemHeight: Math.round(iconSize * (fashion ? 1.5 : 1.2))
  readonly property int itemWidth: Math.round(itemHeight * (fashion ? 1.1 : 1.4))
  readonly property int appIconSize: Math.round(Math.min(itemWidth, itemHeight)
                                                * (fashion ? 0.8 : 0.7))
  readonly property int launcherIconSize: Math.round(Math.min(itemWidth, itemHeight)
                                                     * (fashion ? 0.8 : 0.6))
  readonly property int pluginIconSize: 20
  readonly property int showDesktopWidth: 10

  // Fashion mode leaves this much of the screen free on both sides.
  readonly property int fashionScreenPadding: 30
  readonly property int fashionRadius: 5
  // Space between the panel border and the first and last item.
  readonly property int panelMargin: 1

  // Panel: black, as translucent as the system opacity says.
  readonly property color panelColor: Qt.rgba(0, 0, 0, opacity)

  readonly property color accent: "#2ca7f8"
  readonly property color activeFill: Qt.rgba(44 / 255, 167 / 255, 248 / 255, 0.3)
  readonly property color runningFill: Qt.rgba(1, 1, 1, 0.2)
  readonly property color attentionFill: Qt.rgba(241 / 255, 138 / 255, 46 / 255, 0.8)
  readonly property int activeLineWidth: itemHeight > 50 ? 4 : 2

  readonly property color pluginHoverFill: Qt.rgba(1, 1, 1, 0.1)
  readonly property color text: "white"

  // Hover tips and popups.
  readonly property color popupColor: Qt.rgba(36 / 255, 36 / 255, 36 / 255, 220 / 255)
  readonly property color popupBorder: Qt.rgba(1, 1, 1, 0.05)
  readonly property int tipDelay: 200
}
