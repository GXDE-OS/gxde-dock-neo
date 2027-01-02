// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtQuick.Controls.Gxde as Gx

// The dock's menu, in the look its `look` gives: a panel with a shadow, and one
// highlight for the hovered item.
T.Menu {
  id: control

  // MenuLook, or AppMenuLook for an app item's menu.
  property MenuLookBase look: MenuLook
  // Whether the menu this is a submenu of lists it.
  property bool listed: true

  readonly property bool wayland: Qt.platform.pluginName.startsWith("wayland")
  readonly property int radius: control.look.radius
  // Room for a shadow around the panel. Wayland compositors shadow only
  // some clients' popups, so the menu draws its own there too, and
  // excludeShadow keeps it out of how they place the window.
  readonly property int shadowMargin: control.look.shadowMargin
  // Qt grows popup windows by negative insets on X11 only; on Wayland the
  // room is padding.
  readonly property int windowMargin: wayland ? shadowMargin : 0
  // Wayland before Qt 6.11: Qt places the window's corner, and the shadow
  // room is to be taken off by hand.
  readonly property bool placedByWindow: DockWindow.placesPopupsByWindow() // qmllint disable unqualified
  // There, Qt does not open a submenu on the left where the right has no
  // room either.
  property bool opensLeft: false
  property bool blurBehind: false
  // Whether any item shows an icon, or can be checked: all texts then
  // start after them.
  readonly property bool hasIcons: {
    for (let i = 0; i < count; ++i) {
      const item = itemAt(i)
      if (item && item.hasIcon)
        return true
    }
    return false
  }
  readonly property bool hasCheckable: {
    for (let i = 0; i < count; ++i) {
      const item = itemAt(i)
      if (item && item.checkable)
        return true
    }
    return false
  }

  implicitWidth: Math.ceil(Math.max(implicitBackgroundWidth + leftInset + rightInset,
                                    contentWidth + leftPadding + rightPadding))
  implicitHeight: Math.ceil(Math.max(implicitBackgroundHeight + topInset + bottomInset,
                                     contentHeight + topPadding + bottomPadding))

  leftPadding: windowMargin
  rightPadding: windowMargin
  topPadding: control.look.verticalPadding + windowMargin
  bottomPadding: control.look.verticalPadding + windowMargin
  margins: 0
  overlap: !placedByWindow ? 0
           : opensLeft && parent ? parent.width + width : 2 * shadowMargin
  popupType: T.Popup.Window
  leftInset: windowMargin - shadowMargin
  rightInset: windowMargin - shadowMargin
  topInset: windowMargin - shadowMargin
  bottomInset: windowMargin - shadowMargin

  // Qt opens a window menu at the pointer, whatever position it is given.
  // Wayland does not tell it where the pointer is, and it takes the corner
  // of the item the menu opens on: openAt opens it on this point. On X11 it
  // moves the menu there once open.
  readonly property Item anchorPoint: Item {
    width: 1
    height: 1
  }
  property bool placeOnOpen: false

  // The menu's panel, as it will show: items count as hidden until the
  // menu shows, and a hidden one is 0 high.
  function measure() {
    let width = look.minimumWidth
    let height = 2 * look.verticalPadding
    for (let i = 0; i < count; ++i) {
      const entry = itemAt(i)
      if (entry) {
        width = Math.max(width, entry.implicitWidth)
        height += entry.height
      }
    }
    return Qt.size(width, height)
  }

  // Opens the menu with its panel's top left corner at a global point,
  // kept on the screen.
  function openAtGlobal(item, left, top, size) {
    const screen = DockWindow.screenGeometry // qmllint disable unqualified
    left = Math.max(screen.x, Math.min(left, screen.x + screen.width - size.width))
    top = Math.max(screen.y, Math.min(top, screen.y + screen.height - size.height))
    const corner = item.mapToGlobal(0, 0)
    anchorPoint.parent = item
    anchorPoint.x = Math.round(left - corner.x) - (placedByWindow ? shadowMargin : 0)
    // On Wayland the menu goes below the point, itself a pixel high. A menu
    // that then reached a pixel off the screen would be flipped above it.
    anchorPoint.y = Math.round(top - corner.y)
                    - (placedByWindow ? shadowMargin : wayland ? 1 : 0)
    placeOnOpen = !wayland
    popup(anchorPoint, 0, 0)
  }

  // Opens the menu at a point of an item, going from there away from the
  // screen edge the dock is on.
  function openAt(item, x, y) {
    const size = measure()
    const point = item.mapToGlobal(x, y)
    const edge = DockWindow.position // qmllint disable unqualified
    openAtGlobal(item, edge === "right" ? point.x - size.width : point.x,
                 edge === "bottom" ? point.y - size.height : point.y, size)
  }

  // Opens the menu beside an item, off the side away from the screen edge
  // and centred on it, as the original opens an app's menu.
  function openBeside(item) {
    const size = measure()
    const corner = item.mapToGlobal(0, 0)
    const centre = item.mapToGlobal(item.width / 2, item.height / 2)
    switch (DockWindow.position) { // qmllint disable unqualified
    case "top":
      openAtGlobal(item, centre.x - size.width / 2, corner.y + item.height, size)
      break
    case "left":
      openAtGlobal(item, corner.x + item.width, centre.y - size.height / 2, size)
      break
    case "right":
      openAtGlobal(item, corner.x - size.width, centre.y - size.height / 2, size)
      break
    default:
      openAtGlobal(item, centre.x - size.width / 2, corner.y - size.height, size)
    }
  }

  // The menu's own window, once it has one.
  function ownWindow() {
    const window = background.Window.window
    return window && !(parent && window === parent.Window.window) ? window : null
  }

  // Tells a Wayland compositor that the shadow room is not part of the
  // menu: it would end up between a menu and its submenu, or a menu and the
  // screen edge. It has to know before it first places the window.
  function excludeShadow() {
    const window = ownWindow()
    if (!wayland || !window) {
      return
    }

    DockWindow.prepareShadowedPopup(window, parent === anchorPoint) // qmllint disable unqualified
    if (!DockWindow.popupMarginsComeLate()) { // qmllint disable unqualified
      Gx.WindowEffects.setWindowMargins(window, shadowMargin, shadowMargin, shadowMargin, shadowMargin)
    }

    // Qt hands what is over a submenu to the submenu, and would count its
    // shadow room.
    background.parent.containmentMask = panel
  }

  function updateBlur() {
    const window = ownWindow()
    if (!opened || !window)
      return
    // The shadow takes no clicks: a submenu's lies over its menu.
    if (wayland)
      DockWindow.setWindowRect(window, // qmllint disable unqualified
                               panel.mapToItem(null, 0, 0, panel.width, panel.height))
    blurBehind = control.look.blur && Gx.WindowEffects.isBlurSupported()
    if (blurBehind)
      Gx.WindowEffects.setBlurBehind(window, panel.mapToItem(null, 0, 0, panel.width, panel.height),
                                     radius)
  }

  // Before Qt 6.11.1 a popup window that follows the menu's implicit size
  // loses the negative insets, and with them the shadow room.
  function fitWindow() {
    const window = ownWindow()
    if (!opened || !window)
      return
    const insetsWidth = -Math.min(0, leftInset) - Math.min(0, rightInset)
    const insetsHeight = -Math.min(0, topInset) - Math.min(0, bottomInset)
    if (insetsHeight > 0 && Math.abs(window.height - implicitHeight) < 1)
      window.height = Math.ceil(implicitHeight + insetsHeight)
    if (insetsWidth > 0 && Math.abs(window.width - implicitWidth) < 1)
      window.width = Math.ceil(implicitWidth + insetsWidth)
  }

  onAboutToShow: {
    highlight.placed = false
    if (placedByWindow && parent) {
      const screen = DockWindow.screenGeometry // qmllint disable unqualified
      opensLeft = parent.mapToGlobal(parent.width, 0).x + measure().width
                  > screen.x + screen.width
    }
  }
  onOpened: {
    if (placeOnOpen) {
      placeOnOpen = false
      const window = background.Window.window
      if (window) {
        const point = anchorPoint.mapToGlobal(0, 0)
        window.x = Math.round(point.x) - shadowMargin
        window.y = Math.round(point.y) - shadowMargin
      }
    }
    Qt.callLater(fitWindow)
    Qt.callLater(updateBlur)
  }
  onImplicitWidthChanged: Qt.callLater(fitWindow)
  onImplicitHeightChanged: Qt.callLater(fitWindow)
  onWidthChanged: Qt.callLater(updateBlur)
  onHeightChanged: Qt.callLater(updateBlur)

  delegate: DockMenuItem { }

  contentItem: ListView {
    id: list

    implicitWidth: {
      let width = 0
      for (let i = 0; i < control.count; ++i) {
        const item = control.itemAt(i)
        if (item)
          width = Math.max(width, item.implicitWidth)
      }
      return width
    }
    implicitHeight: contentHeight
    model: control.contentModel
    interactive: Window.window
                 ? contentHeight + control.topPadding + control.bottomPadding > control.height
                 : false
    clip: true
    currentIndex: control.currentIndex
    highlightFollowsCurrentItem: false

    // A disabled item or a separator takes no hover, so the last item hovered
    // would stay highlighted; the highlight goes away instead.
    HoverHandler {
      onPointChanged: {
        if (!hovered)
          return
        const item = list.itemAt(point.position.x, point.position.y)
        if (!item || !item.enabled || item.text === undefined)
          control.currentIndex = -1
      }
    }

    // One highlight for the menu, which slides from item to item.
    Rectangle {
      id: highlight

      readonly property Item target: {
        const item = list.currentItem
        return item && item.highlighted && item.enabled ? item : null
      }
      property bool placed: false

      z: -1
      x: control.look.highlightInset
      width: list.width - 2 * control.look.highlightInset
      height: target ? target.height : 0
      radius: control.look.highlightRadius
      // A highlight close to a rounded corner of the panel follows it.
      readonly property real cornerRadius: control.radius - control.look.highlightInset
      readonly property real topGap: control.look.verticalPadding + y - list.contentY
                                     - control.look.highlightInset
      readonly property real bottomGap: list.height + control.look.verticalPadding - y
                                        + list.contentY - height - control.look.highlightInset
      topLeftRadius: Math.max(radius, cornerRadius - topGap)
      topRightRadius: topLeftRadius
      bottomLeftRadius: Math.max(radius, cornerRadius - bottomGap)
      bottomRightRadius: bottomLeftRadius
      color: control.look.highlightColor
      visible: target !== null

      onTargetChanged: {
        if (!target)
          return
        // The first highlight of a showing appears in place; later ones
        // slide there from the last, also across a disabled item.
        if (!placed || !control.look.highlightSlides)
          slide.enabled = false
        y = target.y
        slide.enabled = true
        placed = true
      }

      Behavior on y {
        id: slide
        NumberAnimation { duration: 150 }
      }
    }
  }

  background: Item {
    implicitWidth: control.look.minimumWidth + 2 * control.shadowMargin
    implicitHeight: 20 + 2 * control.shadowMargin

    Window.onWindowChanged: control.excludeShadow()

    // The shadow only outside the panel, which is see-through over a blur:
    // the panel's shape, blurred by the effect below. RectangularShadow would
    // do, but it came with Qt 6.9, and Debian 13 has 6.8.
    Item {
      id: shadow
      anchors.fill: parent
      visible: false
      layer.enabled: control.shadowMargin > 0

      Rectangle {
        anchors.fill: parent
        anchors.margins: control.shadowMargin
        anchors.topMargin: control.shadowMargin + control.look.shadowOffset
        anchors.bottomMargin: control.shadowMargin - control.look.shadowOffset
        radius: control.radius
        color: control.look.shadowColor
      }
    }

    Item {
      id: panelShape
      anchors.fill: parent
      visible: false
      layer.enabled: control.shadowMargin > 0

      Rectangle {
        anchors.fill: parent
        anchors.margins: control.shadowMargin
        radius: control.radius
      }
    }

    MultiEffect {
      visible: control.shadowMargin > 0
      anchors.fill: parent
      source: shadow
      autoPaddingEnabled: false
      blurEnabled: true
      blur: 1
      blurMax: control.look.shadowBlur
      maskEnabled: true
      maskInverted: true
      maskSource: panelShape
    }

    Rectangle {
      id: panel

      anchors.fill: parent
      anchors.margins: control.shadowMargin
      radius: control.radius
      color: control.look.panelColor(control.blurBehind)

      // Over the panel's colour: as the panel's own border, it would lie on
      // the bare blur.
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: 1
        border.color: control.look.borderColor
      }
    }
  }

  T.Overlay.modal: Rectangle {
    color: Qt.rgba(0, 0, 0, 0.3)
  }

  T.Overlay.modeless: Rectangle {
    color: "transparent"
  }
}
