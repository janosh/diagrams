#import "@preview/cetz:0.5.3": canvas, draw, drawable, util
#import draw: content, grid, line, rect

#set page(width: auto, height: auto, margin: 10pt, fill: none)
#set text(size: 12pt)

// Each edge pair keeps its color through every stage, so it stays visible which edge of
// the square becomes which circle on the torus.
#let rim-color = rgb("#0B5FA5") // vertical edges -> the cylinder rims -> the short circle
#let seam-color = rgb("#B04E09") // horizontal edges -> the seam -> the long circle
#let surface-fill = rgb("#DFE6EF")
#let mesh-stroke = rgb("#A2AEBD") + 0.3pt
#let edge-weight = 1.6pt
#let ink = rgb("#4A5560") // captions, arrows and axes

// === orthographic camera, shared by both 3D panels ===
// The azimuth matters: viewed square-on, a tube's rims collapse to straight lines.
#let azimuth = 27deg
#let elevation = 20deg
#let light = (-0.42, -0.66, 0.62)
#let camera = (
  -calc.sin(azimuth) * calc.cos(elevation),
  -calc.cos(azimuth) * calc.cos(elevation),
  calc.sin(elevation),
)

#let project((x, y, z)) = (
  x * calc.cos(azimuth) - y * calc.sin(azimuth),
  (x * calc.sin(azimuth) + y * calc.cos(azimuth)) * calc.sin(elevation) + z * calc.cos(elevation),
)
#let view-depth((x, y, z)) = (
  (x * calc.sin(azimuth) + y * calc.cos(azimuth)) * calc.cos(elevation) - z * calc.sin(elevation)
)
#let dot(a, b) = a.zip(b).map(((p, q)) => p * q).sum()
#let place-at(point, origin) = project(point).zip(origin).map(((c, o)) => c + o)

// A tube is swept along an axis curve, which reports its center and its outward radial
// direction at each step; the tube's "up" is always z. A straight axis gives a cylinder,
// a closed ring gives a torus, and both then share the drawing and hiding code below.
#let straight-axis(span) = u => ((u * span - span / 2, 0.0, 0.0), (0.0, 1.0, 0.0))
#let ring-axis(ring) = u => {
  let sweep = u * 360deg - 90deg
  let (cos-s, sin-s) = (calc.cos(sweep), calc.sin(sweep))
  ((ring * cos-s, ring * sin-s, 0.0), (cos-s, sin-s, 0.0))
}

#let tube-point(axis, tube, u, v) = {
  let ((cx, cy, cz), (rx, ry, _)) = axis(u)
  let angle = v * 360deg
  let reach = tube * calc.cos(angle)
  (cx + reach * rx, cy + reach * ry, cz + tube * calc.sin(angle))
}

#let tube-normal(axis, u, v) = {
  let (_, (rx, ry, _)) = axis(u)
  let angle = v * 360deg
  (calc.cos(angle) * rx, calc.cos(angle) * ry, calc.sin(angle))
}

// CeTZ has no depth buffer, so quads get painted back to front by hand. Their edges double
// as the surface mesh, which carries the square's grid onto the rolled-up shapes.
#let draw-tube(axis, tube, u-steps, v-steps, origin) = {
  let (row, points, quads) = (v-steps + 1, (), ())
  for iu in range(u-steps + 1) {
    points += range(row).map(iv => tube-point(axis, tube, iu / u-steps, iv / v-steps))
  }
  let depths = points.map(view-depth)
  for iu in range(u-steps) {
    for iv in range(v-steps) {
      let corner = iu * row + iv
      let mid = tube-normal(axis, (iu + 0.5) / u-steps, (iv + 0.5) / v-steps)
      let lambert = calc.max(0.0, dot(mid, light))
      // back faces are the inside of the tube, seen through its open rims: shading them
      // down keeps the cylinder from reading as a capped solid
      let lit = if dot(mid, camera) > 0 { 0.45 + 0.55 * lambert } else { 0.3 + 0.2 * lambert }
      let corners = (corner, corner + row, corner + row + 1, corner + 1)
      let depth = corners.map(array.at.with(depths)).sum()
      quads.push((depth, corners, surface-fill.darken((1 - lit) * 45%)))
    }
  }
  // One CeTZ content drawable of native polygons: a CeTZ `line` per quad compiles ~4x slower.
  let surface = ctx => {
    let pts = util.apply-transform(ctx.transform, ..points.map(pt => place-at(pt, origin)))
    let (xs, ys, _) = array.zip(..pts)
    let (x-lo, x-hi, y-lo, y-hi) = (calc.min(..xs), calc.max(..xs), calc.min(..ys), calc.max(..ys))
    let (mid-x, mid-y) = ((x-lo + x-hi) / 2, (y-lo + y-hi) / 2)
    let pts = pts.map(((x, y, _)) => ((x - mid-x) * ctx.length, (mid-y - y) * ctx.length))
    let body = for (_, corners, fill) in quads.sorted(key: quad => quad.first()).rev() {
      place(polygon(fill: fill, stroke: mesh-stroke, ..corners.map(array.at.with(pts))))
    }
    (ctx: ctx, drawables: drawable.content((mid-x, mid-y, 0), x-hi - x-lo, y-hi - y-lo, (), body))
  }
  (surface,)
}

// Polyline along a curve on the tube, dropping the stretches turned away from the camera
// so the far side stays hidden behind the surface. `full` draws the whole curve, for an open
// rim facing the camera whose far half shows through the opening.
#let draw-visible(
  sample,
  normal-at,
  steps,
  origin,
  stroke,
  arrow: false,
  full: false,
  at-frac: 0.5,
) = {
  // visible stretches as (first, last) step indices; consecutive visible steps form one
  // polyline, as separately stroked segments leave notches at every kink of a thick curve
  let (stretches, start) = ((), none)
  for idx in range(steps) {
    let shown = full or dot(normal-at((idx + 0.5) / steps), camera) > 0
    if shown and start == none { start = idx }
    if not shown and start != none {
      stretches.push((start, idx))
      start = none
    }
  }
  if start != none { stretches.push((start, steps)) }
  // on a closed curve, a stretch reaching the end continues into the one at the start
  let closed = place-at(sample(0), origin)
    .zip(place-at(sample(1), origin))
    .all(((a, b)) => calc.abs(a - b) < 1e-9)
  if (
    closed
      and stretches.len() > 1
      and stretches.first().first() == 0
      and stretches.last().last() == steps
  ) {
    stretches = (
      ((stretches.last().first(), steps + stretches.first().last()),) + stretches.slice(1, -1)
    )
  }
  let at(t) = place-at(sample(if t > 1 { t - 1 } else { t }), origin)
  for (first, last) in stretches {
    line(..range(first, last + 1).map(idx => at(idx / steps)), stroke: stroke)
  }
  // the arrowhead repeats the square's edge direction, so orientation survives the gluing. It
  // sits at-frac of the way along the longest visible stretch, never on the hidden far side.
  if arrow and stretches.len() > 0 {
    let (first, last) = stretches.sorted(key: ((first, last)) => last - first).last()
    let tip = (first + (last - first) * at-frac) / steps
    // a short chord ending at the tip aims the head along the curve it covers, not its tangent
    line(at(tip - 0.03), at(tip), stroke: stroke, mark: (
      end: "stealth",
      fill: stroke.paint,
      scale: 0.5,
    ))
  }
}

// Draw a tube's mesh, longitudinal seam, and circumferential rims in that order. Each rim is
// (position along the axis, whether it is drawn in full as an open end facing the camera, where
// along its visible stretch the arrowhead sits, chosen to keep it clear of the seam).
#let tube-panel(axis, tube, center-x, mesh, seam-steps, rims) = {
  let origin = (center-x, 0)
  draw-tube(axis, tube, ..mesh, origin)
  draw-visible(
    phase => tube-point(axis, tube, phase, 0.25),
    phase => tube-normal(axis, phase, 0.25),
    seam-steps,
    origin,
    seam-color + edge-weight,
    arrow: true,
  )
  for (rim, full, at-frac) in rims {
    draw-visible(
      phase => tube-point(axis, tube, rim, phase),
      phase => tube-normal(axis, rim, phase),
      44,
      origin,
      rim-color + edge-weight,
      arrow: true,
      full: full,
      at-frac: at-frac,
    )
  }
}

// The square's edges as (from, to, paint); color pairs the edges that get glued.
#let square-edges(side) = (
  ((0, 0), (side, 0), seam-color),
  ((0, side), (side, side), seam-color),
  ((0, 0), (0, side), rim-color),
  ((side, 0), (side, side), rim-color),
)

#let caption(x, body) = content((x, -2.6), text(size: 14pt, fill: ink, body), anchor: "north")

#let step-arrow(x, body, paint) = {
  line((x, 0), (x + 1.45, 0), stroke: ink + 0.9pt, mark: (end: "stealth", fill: ink, scale: 0.55))
  content((x + 0.725, 0.2), text(fill: paint, body), anchor: "south")
}

#canvas({
  // === 1. the periodic plane ===
  let cell = 1.3
  for idx in range(-1, 2) {
    let at = idx * cell
    line((at, -1.5 * cell), (at, 1.5 * cell), stroke: rim-color.transparentize(78%) + 0.9pt)
    line((-1.5 * cell, at), (1.5 * cell, at), stroke: seam-color.transparentize(78%) + 0.9pt)
  }
  for (from, to) in (
    ((-1.85 * cell, 0), (1.85 * cell, 0)),
    ((0, -1.85 * cell), (0, 1.85 * cell)),
  ) {
    line(from, to, stroke: ink + 0.7pt, mark: (end: "stealth", fill: ink, scale: 0.5))
  }
  // shifting this cell by 2pi in either direction lands on a copy of itself
  rect((0, 0), (cell, cell), fill: seam-color.transparentize(90%), stroke: none)
  for (from, to, paint) in square-edges(cell) { line(from, to, stroke: paint + 1.4pt) }
  content((cell / 2, -0.22), $2pi$, anchor: "north")
  content((cell + 0.16, cell / 2), $2pi$, anchor: "west")
  caption(0, [plane with $2pi$ periodicity])

  // === 2. the fundamental domain and its two identifications ===
  step-arrow(2.55, [one cell], ink)

  let (square-x, side) = (4.75, 2.15)
  grid(
    (square-x, -side / 2),
    (square-x + side, side / 2),
    step: side / 4,
    stroke: rgb("#78828C").lighten(58%) + 0.35pt,
  )
  // the arrowheads say in which direction the paired edges get glued
  for (from, to, paint) in square-edges(side) {
    let at(t) = (
      square-x + from.at(0) + (to.at(0) - from.at(0)) * t,
      -side / 2 + from.at(1) + (to.at(1) - from.at(1)) * t,
    )
    line(at(0), at(1), stroke: paint + edge-weight)
    line(at(0.5), at(0.512), stroke: paint + edge-weight, mark: (
      end: "stealth",
      fill: paint,
      scale: 0.5,
    ))
  }
  content((square-x - 0.24, 0), text(fill: rim-color)[$a$], anchor: "east")
  content((square-x + side / 2, -side / 2 - 0.16), text(fill: seam-color)[$b$], anchor: "north")
  caption(square-x + side / 2, [fundamental domain])

  // === 3. glue the horizontal pair -> cylinder ===
  step-arrow(7.6, align(center)[glue\ top & bottom], seam-color)

  let cyl-x = 11.3
  // The glued pair is a seam; the two vertical edges are still open rims.
  // the left rim is the open end facing the camera, so it shows in full
  tube-panel(straight-axis(2.7), .62, cyl-x, (20, 18), 24, ((0.0, true, 0.5), (1.0, false, 0.8)))
  caption(cyl-x, [cylinder])

  // === 4. bend it round and glue the rims -> torus ===
  step-arrow(13.5, align(center)[glue\ rim to rim], rim-color)

  let torus-x = 17.1
  // The seam closes the long way round; the two rims fuse into one short circle.
  tube-panel(ring-axis(1.32), .5, torus-x, (36, 16), 72, ((.2, false, 0.3),))
  content((torus-x - 0.1, 1.02), text(fill: seam-color)[$b$], anchor: "south")
  content((torus-x + 1.28, -0.18), text(fill: rim-color)[$a$], anchor: "west")
  caption(torus-x, [torus])
})
