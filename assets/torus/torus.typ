#import "@preview/cetz:0.5.3": canvas, draw, drawable, util
#import draw: content, line, scale, set-transform

#set page(width: auto, height: auto, margin: 4pt, fill: none)
#set text(size: 17pt, fill: black)

#let major-r = 12
#let minor-r = 3
#let v-max = 300
#let axis-len = 20
#let outer-rim = major-r + minor-r
#let arrow = (end: "stealth", fill: black, scale: 0.5)
#let ax-stroke = black + 0.8pt
#let rad-stroke = 1.6pt
// Darker than Typst red (2.3:1 on the torus fill) so the r label stays legible.
#let minor-red = rgb("#c42a1f")

#let torus-pt(u-deg, v-deg) = {
  let (u, v) = (u-deg * 1deg, v-deg * 1deg)
  let rad = major-r + minor-r * calc.cos(u)
  (rad * calc.cos(v), rad * calc.sin(v), -(minor-r * calc.sin(u)))
}

#canvas({
  // pgfplots default 3D view (azimuth 25 deg, elevation 30 deg) to match the original:
  // screen_x = -x sin(az) + y cos(az); screen_y = -(x cos(az) + y sin(az)) sin(el) + z cos(el)
  set-transform((
    (0.4226, -0.9063, 0, 0),
    (-0.4532, -0.2113, 0.8660, 0),
    (0, 0, 1, 0),
    (0, 0, 0, 1),
  ))
  scale(0.34)

  // Surface grid, flattened u-major: n-u x (n-v + 1) points, u wraps around, v runs 0 to v-max,
  // and its quads as corner indices.
  let (n-u, n-v) = (48, 44)
  let (points, quads) = ((), ())
  for u-idx in range(n-u) {
    let (row, next-row) = (u-idx * (n-v + 1), calc.rem(u-idx + 1, n-u) * (n-v + 1))
    quads += range(n-v).map(idx => (row + idx, next-row + idx, next-row + idx + 1, row + idx + 1))
    points += range(n-v + 1).map(v-idx => torus-pt(u-idx * 360 / n-u, v-idx * v-max / n-v))
  }
  // Paint far to near (no depth buffer) by depth along -(camera direction) for the az=25, el=30 view.
  let depths = points.map(((x, y, z)) => 0.785 * x + 0.366 * y + 0.5 * z)
  quads = quads.sorted(key: corners => corners.map(array.at.with(depths)).sum())

  // x/y axes and the lower z-axis first, so the torus body occludes them.
  line((-axis-len, 0, 0), (axis-len, 0, 0), stroke: ax-stroke)
  line((0, axis-len, 0), (0, -axis-len, 0), stroke: ax-stroke)
  line((0, 0, -10), (0, 0, 0), stroke: ax-stroke)

  let (surface-stroke, surface-fill) = (rgb("#9a9a9a") + 0.22pt, rgb("#cdd3da"))
  // One CeTZ content drawable of native polygons: a CeTZ `line` per quad compiles ~8x slower.
  let surface = ctx => {
    let pts = util.apply-transform(ctx.transform, ..points)
    let (xs, ys, _) = array.zip(..pts)
    let (x-lo, x-hi, y-lo, y-hi) = (calc.min(..xs), calc.max(..xs), calc.min(..ys), calc.max(..ys))
    let (mid-x, mid-y) = ((x-lo + x-hi) / 2, (y-lo + y-hi) / 2)
    let pts = pts.map(((x, y, _)) => ((x - mid-x) * ctx.length, (mid-y - y) * ctx.length))
    let body = for corners in quads {
      place(polygon(fill: surface-fill, stroke: surface-stroke, ..corners.map(array.at.with(pts))))
    }
    (ctx: ctx, drawables: drawable.content((mid-x, mid-y, 0), x-hi - x-lo, y-hi - y-lo, (), body))
  }
  (surface,)

  // upper z-axis on top (its lower half is drawn earlier, behind the torus), then axis tips.
  for (start, end, name, label, anchor, pad) in (
    ((0, 0, 0), (0, 0, 10), "z", $z$, "south", 2pt),
    ((outer-rim, 0, 0), (axis-len, 0, 0), "x", $x$, "west", 2pt),
    ((0, -outer-rim, 0), (0, -axis-len, 0), "y", $y$, "north-east", 6pt),
  ) {
    line(start, end, stroke: ax-stroke, mark: arrow, name: name)
    content(name + ".end", label, anchor: anchor, padding: pad)
  }

  // R (blue): origin to tube center at far open slice.
  let v-end = v-max * 1deg
  let (rx, ry) = (major-r * calc.cos(v-end), major-r * calc.sin(v-end))
  line((0, 0, 0), (rx, ry, 0), stroke: blue + rad-stroke, name: "R")
  content(
    ("R.start", 64%, "R.end"),
    text(fill: blue)[major radius $R$],
    anchor: "north",
    padding: 4pt,
  )

  // r (red): minor radius pointing diagonally upward.
  let stretch = 1 + minor-r * 0.5 / major-r
  line(
    (rx, ry, 0),
    (rx * stretch, ry * stretch, minor-r * 0.87),
    stroke: minor-red + rad-stroke,
    name: "r",
  )
  content("r.end", text(fill: minor-red)[minor radius $r$], anchor: "west", padding: (left: 26pt))
})
