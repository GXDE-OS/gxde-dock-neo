// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick
import GxdeDock

// The windows of an app, shown when its dock item is hovered: a row of
// live pictures, or a list of titles where windows cannot be captured.
// Clicking one raises that window. In the GXDE look what the pointer
// brings up fades in and out.
DockPopup {
  id: root

  // The entry's windows: maps of id, title, active and attention.
  property var windows: []
  property bool showPictures: true

  signal activateWindow(var id)
  signal closeWindow(var id)

  Item {
    implicitWidth: cards.implicitWidth
    implicitHeight: cards.implicitHeight

    Grid {
      id: cards
      // Pictures side by side along the dock, titles one under the other.
      columns: root.showPictures && !root.metrics.vertical
               ? Math.max(1, root.windows.length) : 1

      Repeater {
        model: root.windows

        delegate: Item {
          id: card

          required property var modelData

          // Also while the close button has the pointer.
          readonly property bool hovered: cardHover.hovered

          width: root.metrics.previewCardWidth
          height: root.showPictures ? root.metrics.previewCardHeight
                                    : root.metrics.previewRowHeight

          // A window asking for attention.
          Rectangle {
            opacity: card.modelData.attention ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
              enabled: root.metrics.modern
              NumberAnimation { duration: root.metrics.styleDuration; easing.type: Easing.OutCubic }
            }
            anchors.fill: parent
            radius: 5
            color: root.metrics.attentionFill
          }

          // Hover plate of the picture card.
          Rectangle {
            id: plate
            opacity: root.showPictures && card.hovered ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
              enabled: root.metrics.modern
              NumberAnimation { duration: root.metrics.styleDuration; easing.type: Easing.OutCubic }
            }
            anchors.fill: parent
            anchors.margins: root.metrics.previewCardInset
            radius: 4
            color: Qt.rgba(1, 1, 1, 0.3)
          }

          // Hover plate of the title row.
          Rectangle {
            opacity: !root.showPictures && card.hovered ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
              enabled: root.metrics.modern
              NumberAnimation { duration: root.metrics.styleDuration; easing.type: Easing.OutCubic }
            }
            anchors.fill: parent
            color: Qt.rgba(1, 1, 1, 0.2)
          }

          WindowThumbnail {
            id: picture
            visible: root.showPictures
            anchors.fill: parent
            anchors.margins: root.metrics.previewCardInset
            windowId: card.modelData.id
          }

          // No picture yet: the title stands in for it.
          Text {
            visible: !root.showPictures || !picture.hasImage
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: close.width + 10
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: root.showPictures ? Text.AlignHCenter
                                                   : Text.AlignLeft
            text: card.modelData.title
            color: root.metrics.text
            elide: Text.ElideRight
          }

          // The title over the hovered picture.
          Item {
            opacity: root.showPictures && card.hovered && picture.hasImage ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
              enabled: root.metrics.modern
              NumberAnimation { duration: root.metrics.styleDuration; easing.type: Easing.OutCubic }
            }
            anchors.left: plate.left
            anchors.right: plate.right
            anchors.bottom: plate.bottom
            height: 25
            clip: true

            Rectangle {
              anchors.fill: parent
              anchors.topMargin: -radius
              radius: 4
              color: Qt.rgba(0, 0, 0, 0.3)
            }

            Text {
              anchors.fill: parent
              anchors.leftMargin: 4
              anchors.rightMargin: 4
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              text: card.modelData.title
              color: "white"
              elide: Text.ElideRight
            }
          }

          HoverHandler {
            id: cardHover
          }

          MouseArea {
            id: cardArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.activateWindow(card.modelData.id)
          }

          PreviewCloseButton {
            id: close
            opacity: card.hovered ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
              enabled: root.metrics.modern
              NumberAnimation { duration: root.metrics.styleDuration; easing.type: Easing.OutCubic }
            }
            anchors.right: parent.right
            anchors.top: root.showPictures ? parent.top : undefined
            anchors.verticalCenter: root.showPictures ? undefined
                                                      : parent.verticalCenter
            anchors.rightMargin: root.showPictures ? 0 : 3
            onClicked: root.closeWindow(card.modelData.id)
          }
        }
      }
    }
  }
}
