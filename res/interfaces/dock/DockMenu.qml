// SPDX-License-Identifier: GPL-3.0-or-later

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
  // Room for a shadow around the panel, on X11 only. On Wayland the panel
  // fills the window: the compositor places and flips popups by their
  // windows, and room around the panel would end up between a menu and its
  // submenu.
  readonly property int shadowMargin: control.look.shadowMargin(wayland)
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

  leftPadding: 0
  rightPadding: 0
  topPadding: control.look.verticalPadding
  bottomPadding: control.look.verticalPadding
  margins: 0
  overlap: 0
  popupType: T.Popup.Window
  leftInset: -shadowMargin
  rightInset: -shadowMargin
  topInset: -shadowMargin
  bottomInset: -shadowMargin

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
    let height = topPadding + bottomPadding
    for (let i = 0; i < count; ++i) {
      const entry = itemAt(i)
      if (entry) {
        width = Math.max(width, entry.implicitWidth)
        height += entry.height
      }
    }
    return Qt.size(width + leftPadding + rightPadding, height)
  }

  // Opens the menu with its panel's top left corner at a global point,
  // kept on the screen.
  function openAtGlobal(item, left, top, size) {
    const screen = DockWindow.screenGeometry // qmllint disable unqualified
    left = Math.max(screen.x, Math.min(left, screen.x + screen.width - size.width))
    top = Math.max(screen.y, Math.min(top, screen.y + screen.height - size.height))
    const corner = item.mapToGlobal(0, 0)
    anchorPoint.parent = item
    anchorPoint.x = Math.round(left - corner.x)
    anchorPoint.y = Math.round(top - corner.y)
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

  function updateBlur() {
    const window = background.Window.window
    if (!opened || !window || (parent && window === parent.Window.window))
      return
    blurBehind = control.look.blur && Gx.WindowEffects.isBlurSupported()
    if (blurBehind)
      Gx.WindowEffects.setBlurBehind(window, panel.mapToItem(null, 0, 0, panel.width, panel.height),
                                     radius)
  }

  // Before Qt 6.11.1 a popup window that follows the menu's implicit size
  // loses the negative insets, and with them the shadow room.
  function fitWindow() {
    const window = background.Window.window
    if (!opened || !window || (parent && window === parent.Window.window))
      return
    const insetsWidth = -Math.min(0, leftInset) - Math.min(0, rightInset)
    const insetsHeight = -Math.min(0, topInset) - Math.min(0, bottomInset)
    if (insetsHeight > 0 && Math.abs(window.height - implicitHeight) < 1)
      window.height = Math.ceil(implicitHeight + insetsHeight)
    if (insetsWidth > 0 && Math.abs(window.width - implicitWidth) < 1)
      window.width = Math.ceil(implicitWidth + insetsWidth)
  }

  onAboutToShow: highlight.placed = false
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
      readonly property real topGap: control.topPadding + y - list.contentY - control.look.highlightInset
      readonly property real bottomGap: control.height - control.topPadding - y + list.contentY
                                        - height - control.look.highlightInset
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

    // The shadow only outside the panel, which is see-through over a blur.
    Item {
      id: shadow
      anchors.fill: parent
      visible: false
      layer.enabled: control.shadowMargin > 0

      RectangularShadow {
        anchors.fill: parent
        anchors.margins: control.shadowMargin
        radius: control.radius
        offset.y: control.look.shadowOffset
        blur: control.look.shadowBlur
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
      border.width: 1
      border.color: control.look.borderColor
    }
  }

  T.Overlay.modal: Rectangle {
    color: Qt.rgba(0, 0, 0, 0.3)
  }

  T.Overlay.modeless: Rectangle {
    color: "transparent"
  }
}
