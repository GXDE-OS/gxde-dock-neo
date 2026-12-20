// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Templates as T
import QtQuick.Controls.Gxde as Gx

T.MenuSeparator {
  implicitWidth: 162
  implicitHeight: 2
  topPadding: 0
  bottomPadding: 0
  leftPadding: 6
  rightPadding: 6

  contentItem: Rectangle {
    implicitHeight: 2
    color: Gx.GxdePalette.dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.1)
  }
}
