// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The icon of a dragged app. It follows the pointer in a window of its own,
// so it can leave the dock: a tooltip-type window that lets the pointer
// through. Dropped well above the dock it spins away; anywhere else it
// glides back to its place.
Window {
  id: root

  required property DockMetrics metrics
  property string iconName
  // A tray icon's picture, shown instead of a theme icon, at its own size.
  property string imageSource
  property int imageSize: 16
  // A picture that is not square: its height.
  property int imageHeight: imageSize
  // The picture is a grab of an item, which is drawn at its own size.
  property bool grabbed: false
  property int size: 32
  // Dropping now would take the app off the dock.
  property bool removable: false

  function start(dock, name, iconSize, pos) {
    transientParent = dock
    iconName = name
    imageSource = ""
    grabbed = false
    size = iconSize
    removable = false
    back.stop()
    away.stop()
    spinner.scale = 1
    spinner.rotation = 0
    spinner.opacity = 1
    moveTo(pos)
    visible = true
  }

  // Follows the pointer with a tray icon's picture.
  function startImage(dock, source, pictureSize, cellSize, pos) {
    start(dock, "", cellSize, pos)
    imageSource = source
    imageSize = pictureSize
    imageHeight = pictureSize
  }

  // Follows the pointer with a picture of an item, at its size.
  function startPicture(dock, source, pictureWidth, pictureHeight, pos) {
    start(dock, "", Math.max(pictureWidth, pictureHeight), pos)
    grabbed = true
    imageSource = source
    imageSize = pictureWidth
    imageHeight = pictureHeight
  }

  // Gone at once, where a dropped tray icon has its new place already.
  function drop() {
    visible = false
    finished()
  }

  function moveTo(pos) {
    x = Math.round(pos.x - width / 2)
    y = Math.round(pos.y - height / 2)
  }

  // Spins and fades out where it was dropped.
  function vanish() {
    away.start()
  }

  // Glides to the given global position of the icon's top left corner.
  function returnTo(pos) {
    backX.to = Math.round(pos.x)
    backY.to = Math.round(pos.y)
    back.start()
  }

  // Ends an animation still running at once. Stopping one does not count as
  // finishing it, and what waits for that would be left waiting.
  function settle() {
    if (!back.running && !away.running)
      return
    back.stop()
    away.stop()
    visible = false
    finished()
  }

  signal finished()

  flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
         | Qt.WindowTransparentForInput
  color: "transparent"
  width: size
  height: size

  // The animations turn this; the icon inside shows whether a drop here
  // would remove the app.
  Item {
    id: spinner
    anchors.fill: parent

    DockIcon {
      visible: root.imageSource === ""
      anchors.fill: parent
      size: root.size
      source: root.iconName
      opacity: root.removable ? 0.5 : 1
    }

    Image {
      visible: root.imageSource !== ""
      anchors.centerIn: parent
      width: root.imageSize
      height: root.imageHeight
      sourceSize: root.grabbed ? undefined
                               : Qt.size(width * Screen.devicePixelRatio,
                                         height * Screen.devicePixelRatio)
      source: root.imageSource
      cache: false
      smooth: true
    }
  }

  ParallelAnimation {
    id: away
    NumberAnimation {
      target: spinner; property: "scale"; to: 0
      duration: root.metrics.dragAnimationDuration
    }
    NumberAnimation {
      target: spinner; property: "rotation"; to: 90
      duration: root.metrics.dragAnimationDuration
    }
    NumberAnimation {
      target: spinner; property: "opacity"; to: 0
      duration: root.metrics.dragAnimationDuration
    }
    onFinished: {
      root.visible = false
      root.finished()
    }
  }

  ParallelAnimation {
    id: back
    NumberAnimation {
      id: backX
      target: root; property: "x"
      duration: root.metrics.dragAnimationDuration
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      id: backY
      target: root; property: "y"
      duration: root.metrics.dragAnimationDuration
      easing.type: Easing.OutCubic
    }
    onFinished: {
      root.visible = false
      root.finished()
    }
  }
}
