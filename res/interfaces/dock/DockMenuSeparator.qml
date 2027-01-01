// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import QtQuick.Templates as T

// A line between the items of a DockMenu, in the look MenuLook gives.
T.MenuSeparator {
  implicitWidth: MenuLook.minimumWidth
  implicitHeight: MenuLook.separatorHeight
  topPadding: 0
  bottomPadding: 0
  leftPadding: MenuLook.separatorInset
  rightPadding: MenuLook.separatorInset

  contentItem: Item {
    implicitHeight: MenuLook.separatorHeight

    Rectangle {
      width: parent.width
      height: MenuLook.separatorLine
      // DTK2 draws a 1px line through the middle of a 5px item.
      y: Math.floor((parent.height - height) / 2)
      color: MenuLook.separatorColor
    }
  }
}
