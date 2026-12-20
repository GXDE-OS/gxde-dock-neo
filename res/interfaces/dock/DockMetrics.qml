// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// Every size and colour of the dock, derived from the icon size and the mode
// the way the original gxde-dock derives them.
QtObject {
  required property bool fashion
  required property int iconSize
  required property real opacity

  // The original's plugins: the setting each keeps its switch in, and
  // whether it is on when the setting is not there. Others are on unless
  // turned off with "enable".
  readonly property var pluginSwitches: ({
    "trash": { key: "enable", on: false },
    "system-monitor": { key: "enable", on: false },
    "sys_monitor": { key: "disabled", on: true },
    "shutdown": { key: "enable", on: false },
    "permission-monitor": { key: "disabled", on: true },
    "onboard": { key: "enable", on: false },
    "grand-search": { key: "disabled", on: true },
  })

  // Whether a plugin is on, as the original dock keeps it.
  function pluginOn(name) {
    const settings = PluginSettings.settings[name] // qmllint disable unqualified
    const sw = pluginSwitches[name] || { key: "enable", on: true }
    const value = settings ? settings[sw.key] : undefined
    if (value === undefined)
      return sw.on
    return sw.key === "disabled" ? value !== true : value === true
  }

  function setPluginOn(name, on) {
    const sw = pluginSwitches[name] || { key: "enable", on: true }
    PluginSettings.setValue(name, sw.key, sw.key === "disabled" ? !on : on) // qmllint disable unqualified
  }

  // Item cells. Efficient: a wide 1.2x-tall cell; fashion: a taller,
  // nearly square cell.
  readonly property int itemHeight: Math.round(iconSize * (fashion ? 1.5 : 1.2))
  readonly property int itemWidth: Math.round(itemHeight * (fashion ? 1.1 : 1.4))
  readonly property int appIconSize: Math.round(Math.min(itemWidth, itemHeight)
                                                * (fashion ? 0.8 : 0.7))
  readonly property int launcherIconSize: Math.round(Math.min(itemWidth, itemHeight)
                                                     * (fashion ? 0.8 : 0.7))
  // Tray and system items of the efficient mode.
  readonly property int trayCellSize: 26
  readonly property int trayIconSize: 16
  // The container of the efficient mode's hidden tray icons: its arrow
  // item, and the cells of the icons in its popup.
  readonly property int containerWidth: 24
  readonly property int containerCellSize: 30
  // Fashion mode's tray: icons on plates of 0.6 of an item, this far apart.
  readonly property int fashionTrayCell: Math.round(Math.min(itemWidth, itemHeight) * 0.6)
  readonly property int fashionTraySpacing: 10
  readonly property int fashionTrayFoldDuration: 300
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
  // Hovering an item this long opens its tip or window preview. Moving on
  // to the next item while one is open switches at once.
  readonly property int tipDelay: 500
  readonly property int tipSwitchDelay: 50
  // A preview stays this long after the pointer left it, to reach it.
  readonly property int previewHideDelay: 300

  // Window previews: one card a window.
  readonly property int previewCardWidth: 200
  readonly property int previewCardHeight: 130
  // A card without a picture of the window, a title only.
  readonly property int previewRowHeight: 30
  readonly property int previewCardInset: 8

  // Dragging an app: how far the pointer moves before the drag starts, and
  // how far above the dock, in dock heights, a drop takes the app off it.
  readonly property int dragThreshold: 20
  readonly property real dragRemoveDistance: 3
  readonly property int dragAnimationDuration: 300

  // True while one of the dock's menus is open: no tips meanwhile.
  property bool menuOpen: false
  // The key of the app being dragged, empty when none is.
  property string draggedKey: ""
  // The service of the tray icon being dragged, empty when none is.
  property string trayDragged: ""
  // No tips or previews while an app or a tray icon is dragged.
  readonly property bool dragging: draggedKey !== "" || trayDragged !== ""
  // The tip or preview on screen. Only one is open at a time.
  property var openPopup: null
  // When the last tip or preview closed, for switching between items.
  property real popupClosedAt: 0
}
