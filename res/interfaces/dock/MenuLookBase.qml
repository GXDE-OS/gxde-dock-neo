// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Gxde as Gx

// How a dock menu looks, after one of GXDE's kinds of system menu: "dtk2",
// the menus of its DTK2 apps, which the original dock shows in both its
// modes; "ddark2", the dark DTK2 menu the original gives its app items,
// painted as it paints it on Wayland; or "frosted", the see-through menus of
// its DTK6 apps. MenuLook and AppMenuLook are the two the dock uses.
QtObject {
  property string style: "dtk2"
  property bool dark: Gx.GxdePalette.dark

  readonly property bool ddark2: style === "ddark2"
  readonly property bool dtk2: style === "dtk2" || ddark2

  // The panel.
  readonly property int radius: ddark2 ? 8 : dtk2 ? 7 : 6
  readonly property int verticalPadding: dtk2 ? 4 : 8
  // Frosted menus are see-through over a blur of what is behind them;
  // DTK2 ones are nearly solid, without one.
  readonly property bool blur: !dtk2
  function panelColor(blurred) {
    if (ddark2)
      return Qt.rgba(32 / 255, 32 / 255, 32 / 255, 0.92)
    if (dtk2)
      return dark ? Qt.rgba(49 / 255, 49 / 255, 49 / 255, 0.93) : Qt.rgba(1, 1, 1, 0.93)
    const base = dark ? Qt.rgba(37 / 255, 37 / 255, 37 / 255, 1)
                      : Qt.rgba(248 / 255, 248 / 255, 248 / 255, 1)
    return blurred ? Qt.alpha(base, 0.3) : base
  }
  readonly property color borderColor: ddark2 ? "transparent"
                                      : dtk2 ? Qt.rgba(0, 0, 0, 0.1) : Qt.rgba(0, 0, 0, 0.15)

  // The shadow, and the room the window keeps around the panel for it.
  readonly property int shadowBlur: ddark2 ? 10 : dtk2 ? 15 : 12
  readonly property int shadowOffset: ddark2 ? 2 : dtk2 ? 4 : 0
  readonly property color shadowColor: ddark2 ? Qt.rgba(0, 0, 0, 0.2)
                                       : dtk2 ? Qt.rgba(0, 0, 0, 100 / 255) : Qt.rgba(0, 0, 0, 0.06)
  // Menus leave their shadow to the compositor on Wayland, where room
  // around the panel would open a gap to their submenus.
  function shadowMargin(wayland) {
    return wayland ? 0 : shadowBlur + shadowOffset
  }

  // The items.
  readonly property color textColor: dtk2 ? (dark ? "#ffffff" : "#191919")
                                          : (dark ? "#ffffff" : "#000000")
  readonly property color highlightColor: dtk2 ? (dark ? "#61b5f8" : "#2ca7f8") : "#0081ff"
  readonly property color highlightedTextColor: "#ffffff"
  // DTK2 fills the whole item inside the border; frosted menus inset a
  // rounded highlight, which slides from item to item.
  readonly property int highlightInset: dtk2 ? 1 : 6
  readonly property int highlightRadius: dtk2 ? 0 : 6
  readonly property bool highlightSlides: !dtk2
  function itemHeight(fontHeight) {
    return dtk2 ? Math.ceil(fontHeight) + 7 : Math.max(20, Math.ceil(fontHeight) + 8)
  }
  readonly property int minimumWidth: dtk2 ? 100 : 162

  // Separators.
  readonly property int separatorHeight: dtk2 ? 5 : 2
  readonly property int separatorLine: dtk2 ? 1 : 2
  readonly property int separatorInset: dtk2 ? 5 : 6
  readonly property color separatorColor: dtk2 ? (dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1))
                                               : (dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.1))
}
