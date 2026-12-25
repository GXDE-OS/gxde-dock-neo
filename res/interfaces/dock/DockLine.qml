// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

// Items one after the other along the dock: left to right above or below
// the screen, top to bottom beside it, centred across. Like a Row, it
// leaves out items that are hidden or have no size.
Grid {
  property bool vertical: false

  // Only the columns change, so a switch never passes through one row of
  // one column; the rows follow from them.
  columns: vertical ? 1 : 1000
  horizontalItemAlignment: Grid.AlignHCenter
  verticalItemAlignment: Grid.AlignVCenter
}
