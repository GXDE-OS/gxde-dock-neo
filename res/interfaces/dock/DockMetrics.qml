// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Controls.Gxde as Gx

// Every size and colour of the dock, derived from the icon size, the mode
// and the edge the way the original gxde-dock derives them.
QtObject {
  required property bool fashion
  // The modern look of either mode: the same layout, drawn anew.
  property bool modern: false
  required property int iconSize
  required property real opacity
  // The screen edge: "top", "right", "bottom" or "left".
  property string position: "bottom"

  // Along the left or right edge, the items stack top to bottom.
  readonly property bool vertical: position === "left" || position === "right"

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

  // Whether a plugin is on. The switch is this dock's own.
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
  // How far the dock reaches into the screen. An item keeps its size on
  // every edge, as in the original: along the left or right edge the dock
  // is as wide as an item.
  readonly property int thickness: vertical ? itemWidth : itemHeight

  property int squeeze: 0
  readonly property int cellWidth: itemWidth - (fashion && !vertical ? squeeze : 0)
  readonly property int cellHeight: itemHeight - (fashion && vertical ? squeeze : 0)
  readonly property int appIconSize: Math.round(Math.min(cellWidth, cellHeight)
                                                * (fashion ? 0.8 : 0.7))
  readonly property int launcherIconSize: Math.round(Math.min(cellWidth, cellHeight)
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
  // Whether what the dock leaves transparent shows the desktop.
  property bool composited: true
  // A soft shadow around the panel, as the original's V23 mode casts:
  // this wide, fading out from this alpha (of 255) at the panel as the
  // square of the distance left.
  readonly property int shadowSize: 10
  readonly property int shadowAlpha: 40

  // The modern look: light from the screen edge. The panel is a shade
  // lighter on its side into the screen, with a glass edge along that
  // side; under the apps light rises from the edge, the original's
  // indicator bar at its core in fashion mode, the original's cell filled
  // with it in efficient mode.
  readonly property int panelRadius: !fashion ? 0 : modern ? 8 : fashionRadius
  readonly property color panelLift: Qt.rgba(0.15, 0.16, 0.18, opacity)
  readonly property color glassClear: Qt.rgba(1, 1, 1, fashion ? 0.08 : 0.05)
  readonly property color glassLight: Qt.rgba(1, 1, 1, fashion ? 0.16 : 0.1)
  readonly property real glassSheen: fashion ? 0.045 : 0.03
  // The fashion glow, as shares of the cell: how far along the edge, and
  // how far into the screen.
  readonly property real glowLength: 0.9
  readonly property real glowReach: 0.55
  readonly property color attention: Qt.rgba(241 / 255, 138 / 255, 46 / 255, 1)
  readonly property int styleDuration: 200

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
  // A hiding dock shows this long after the pointer reaches it, and hides
  // this long after it leaves, as the original's defaults.
  readonly property int showDelay: 100
  readonly property int hideDelay: 100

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
  // The fashion plugin item being dragged, null when none is.
  property Item pluginDragged: null
  // No tips or previews while an app, a tray icon or a plugin is dragged.
  readonly property bool dragging: draggedKey !== "" || trayDragged !== ""
                                   || pluginDragged !== null
  // Drags of an item that DockItemArea moves for it (fashion plugins):
  // global positions, for the dock to follow.
  signal itemDragStarted(Item item, point pos)
  signal itemDragMoved(Item item, point pos)
  signal itemDragEnded(Item item, point pos)
  // The tip or preview on screen. Only one is open at a time.
  property var openPopup: null
  // When the last tip or preview closed, for switching between items.
  property real popupClosedAt: 0

  // Popups open beside the dock, their arrows pointing back at it.
  readonly property int arrowDirection: position === "top" ? Gx.ArrowRectangle.ArrowTop
    : position === "left" ? Gx.ArrowRectangle.ArrowLeft
    : position === "right" ? Gx.ArrowRectangle.ArrowRight
    : Gx.ArrowRectangle.ArrowBottom
  readonly property int popupArrowWidth: 18
  readonly property int popupRadius: 6

  // Where along a popup's edge of the given length its arrow can point: at
  // an item in the corner of the screen it would stick out past the popup's
  // rounded corner, and be cut off. The pixel more is for the border, half
  // of which moves the corner in: the outline must not turn back on itself.
  function arrowWithin(at, length) {
    const inset = Math.min(popupRadius + popupArrowWidth / 2 + 1, length / 2)
    return Math.max(inset, Math.min(at, length - inset))
  }

  // Where a popup of the given size goes: off the side of the item away
  // from the screen edge, by gap, centred on the item along the dock and
  // kept on the screen. Global coordinates, and where along its edge the
  // arrow points, for the arrow to follow the item when the popup is
  // pushed aside.
  function placeBeside(item, width, height, gap) {
    const screen = DockWindow.screenGeometry // qmllint disable unqualified
    const margin = 4
    const corner = item.mapToGlobal(0, 0)
    const centre = item.mapToGlobal(item.width / 2, item.height / 2)
    const clamp = (value, low, high) => Math.max(low, Math.min(value, high))
    if (vertical) {
      const y = clamp(Math.round(centre.y - height / 2), screen.y + margin,
                      screen.y + screen.height - height - margin)
      const x = position === "left" ? corner.x + item.width + gap
                                    : corner.x - gap - width
      return { x: Math.round(x), y: y, arrow: arrowWithin(Math.round(centre.y - y), height) }
    }
    const x = clamp(Math.round(centre.x - width / 2), screen.x + margin,
                    screen.x + screen.width - width - margin)
    const y = position === "top" ? corner.y + item.height + gap
                                 : corner.y - gap - height
    return { x: x, y: Math.round(y), arrow: arrowWithin(Math.round(centre.x - x), width) }
  }

  // How far the global point is off the dock, into the screen: how far an
  // app has been dragged away.
  function distanceOff(pos, window) {
    switch (position) {
    case "top": return pos.y - (window.y + window.height)
    case "left": return pos.x - (window.x + window.width)
    case "right": return window.x - pos.x
    default: return window.y - pos.y
    }
  }

  // The global point's place along the dock.
  function along(pos) {
    return vertical ? pos.y : pos.x
  }
}
