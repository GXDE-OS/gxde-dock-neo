// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Shapes

// A digit of seven segments, as an LCD clock shows it: the fashion clock's
// face. The outer segments are trapezoids and the middle one a hexagon;
// where two meet, their ends are cut at 45° and kept a hair apart. Each is a
// ninth of the height thick.
Shape {
  id: root

  property int digit: 0
  property color color: "#002422"

  // The segments lit for each digit: a top, b upper right, c lower right,
  // d bottom, e lower left, f upper left, g middle.
  readonly property var litSegments: ["abcdef", "bc", "abdeg", "abcdg", "bcfg",
                                      "acdfg", "acdefg", "abc", "abcdefg", "abcdfg"]

  // The outline of the lit segments, as SVG path data.
  readonly property string outline: {
    const w = width
    const h = height
    const t = h / 9
    const gap = t * 0.2
    const mid = h / 2
    const shapes = {
      a: [[gap, 0], [w - gap, 0], [w - gap - t, t], [gap + t, t]],
      b: [[w, gap], [w, mid - gap], [w - t, mid - gap - t / 2], [w - t, gap + t]],
      c: [[w, mid + gap], [w, h - gap], [w - t, h - gap - t], [w - t, mid + gap + t / 2]],
      d: [[gap + t, h - t], [w - gap - t, h - t], [w - gap, h], [gap, h]],
      e: [[0, mid + gap], [t, mid + gap + t / 2], [t, h - gap - t], [0, h - gap]],
      f: [[0, gap], [t, gap + t], [t, mid - gap - t / 2], [0, mid - gap]],
      g: [[gap + t / 2, mid], [gap + t, mid - t / 2], [w - gap - t, mid - t / 2],
          [w - gap - t / 2, mid], [w - gap - t, mid + t / 2], [gap + t, mid + t / 2]],
    }
    const lit = litSegments[Math.max(0, Math.min(9, digit))]
    let path = ""
    for (const name of lit) {
      const points = shapes[name]
      path += "M " + points[0][0] + " " + points[0][1]
      for (let i = 1; i < points.length; ++i)
        path += " L " + points[i][0] + " " + points[i][1]
      path += " Z "
    }
    return path
  }

  preferredRendererType: Shape.CurveRenderer

  ShapePath {
    fillColor: root.color
    strokeColor: "transparent"
    strokeWidth: 0
    PathSvg { path: root.outline }
  }
}
