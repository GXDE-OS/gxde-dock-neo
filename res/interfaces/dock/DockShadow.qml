// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

import QtQuick

// The shadow the panel casts on the desktop, as in the original's V23
// mode: `size` wide all around the panel, its darkness falling from
// `peakAlpha` (of 255) at the panel to nothing as the square of the
// distance left. The panel sits on the screen edge, so only its other sides
// cast one; and its colour is see-through, so nothing is drawn under it.
Canvas {
  id: root

  required property Item target
  property string edge: "bottom"
  // The panel's corners away from the edge.
  property real radius: 0
  property int size: 10
  property int peakAlpha: 40

  x: target.x - size
  y: target.y - size
  width: target.width + 2 * size
  height: target.height + 2 * size
  antialiasing: true

  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onRadiusChanged: requestPaint()
  onEdgeChanged: requestPaint()
  onSizeChanged: requestPaint()
  onPeakAlphaChanged: requestPaint()

  onPaint: {
    const ctx = getContext("2d")
    ctx.reset()
    const s = size
    if (s <= 0 || target.width <= 0 || target.height <= 0)
      return
    // The panel, reaching on past the screen edge, so that only its
    // corners away from the edge come out round.
    const reach = radius + s
    let x = s
    let y = s
    let w = target.width
    let h = target.height
    switch (edge) {
    case "top": y -= reach; h += reach; break
    case "left": x -= reach; w += reach; break
    case "right": w += reach; break
    default: h += reach
    }
    // Ever smaller copies of the panel, each a little darker over the last,
    // add up to the falloff.
    for (let spread = s; spread > 0; --spread) {
      const inner = 1 - (spread - 1) / s
      const outer = 1 - spread / s
      const alpha = Math.max(1, Math.round(peakAlpha * (inner * inner - outer * outer)))
      ctx.fillStyle = Qt.rgba(0, 0, 0, alpha / 255)
      ctx.beginPath()
      ctx.roundedRect(x - spread, y - spread, w + 2 * spread, h + 2 * spread,
                      radius + spread, radius + spread)
      ctx.fill()
    }
    ctx.globalCompositeOperation = "destination-out"
    ctx.fillStyle = "black"
    ctx.beginPath()
    ctx.roundedRect(x, y, w, h, radius, radius)
    ctx.fill()
  }
}
