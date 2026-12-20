// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtQuick.Controls.Gxde as Gx

// The dock's menu, in the look MenuLook gives: a panel with a shadow, and one
// highlight for the hovered item.
T.Menu {
  id: control

  readonly property bool wayland: Qt.platform.pluginName.startsWith("wayland")
  readonly property int radius: MenuLook.radius
  // Room for a shadow around the panel, on X11 only. On Wayland the panel
  // fills the window: the compositor places and flips popups by their
  // windows, and room around the panel would end up between a menu and its
  // submenu.
  readonly property int shadowMargin: MenuLook.shadowMargin(wayland)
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
  topPadding: MenuLook.verticalPadding
  bottomPadding: MenuLook.verticalPadding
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

  // Opens the menu at a point of an item, going up from there: the dock
  // sits at the bottom of the screen.
  function openAt(item, x, y) {
    // Items count as hidden until the menu shows; a hidden one is 0 high.
    let height = topPadding + bottomPadding
    for (let i = 0; i < count; ++i) {
      const entry = itemAt(i)
      if (entry)
        height += entry.height
    }
    anchorPoint.parent = item
    anchorPoint.x = x
    anchorPoint.y = y - height
    placeOnOpen = !wayland
    popup(anchorPoint, 0, 0)
  }

  function updateBlur() {
    const window = background.Window.window
    if (!opened || !window || (parent && window === parent.Window.window))
      return
    blurBehind = MenuLook.blur && Gx.WindowEffects.isBlurSupported()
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
      x: MenuLook.highlightInset
      width: list.width - 2 * MenuLook.highlightInset
      height: target ? target.height : 0
      radius: MenuLook.highlightRadius
      // A highlight close to a rounded corner of the panel follows it.
      readonly property real cornerRadius: control.radius - MenuLook.highlightInset
      readonly property real topGap: control.topPadding + y - list.contentY - MenuLook.highlightInset
      readonly property real bottomGap: control.height - control.topPadding - y + list.contentY
                                        - height - MenuLook.highlightInset
      topLeftRadius: Math.max(radius, cornerRadius - topGap)
      topRightRadius: topLeftRadius
      bottomLeftRadius: Math.max(radius, cornerRadius - bottomGap)
      bottomRightRadius: bottomLeftRadius
      color: MenuLook.highlightColor
      visible: target !== null

      onTargetChanged: {
        if (!target)
          return
        // The first highlight of a showing appears in place; later ones
        // slide there from the last, also across a disabled item.
        if (!placed || !MenuLook.highlightSlides)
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
    implicitWidth: MenuLook.minimumWidth + 2 * control.shadowMargin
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
        offset.y: MenuLook.shadowOffset
        blur: MenuLook.shadowBlur
        color: MenuLook.shadowColor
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
      color: MenuLook.panelColor(control.blurBehind)
      border.width: 1
      border.color: MenuLook.borderColor
    }
  }

  T.Overlay.modal: Rectangle {
    color: Qt.rgba(0, 0, 0, 0.3)
  }

  T.Overlay.modeless: Rectangle {
    color: "transparent"
  }
}
