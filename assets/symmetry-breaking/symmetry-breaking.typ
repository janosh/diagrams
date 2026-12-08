#import "@preview/cetz:0.5.3": canvas, draw, drawable, matrix, util
#import draw: circle, content, line, on-layer, rotate, scale, set-style, set-transform, translate
#let label-size = 12pt
#let paragraph-size = 14pt
#let heading-size = 16pt

#let card_body(title, body, caption) = block(
  width: 100%,
  inset: 12pt,
  radius: 8pt,
  fill: rgb("#cdd3da"),
  breakable: false,
)[
  #text(size: heading-size, weight: "bold", title)
  #v(8pt)
  // Measure unconstrained artwork before scaling, including content wider than its card.
  #layout(size => {
    let artwork = text(size: label-size, body)
    std.scale(size.width / measure(artwork).width * 100%, reflow: true, artwork)
  })
  #v(7pt)
  #text(size: paragraph-size, caption)
]

#let card-grid(columns: 2, ..cards) = layout(size => {
  let rows = cards
    .pos()
    .chunks(columns)
    .map(row => {
      let ratios = row.map(card => {
        let bounds = measure(text(size: label-size, card.at(1)))
        bounds.width / bounds.height
      })
      let available = size.width - 12pt * (row.len() - 1) - 24pt * row.len()
      grid(
        columns: ratios.map(ratio => 24pt + available * ratio / ratios.sum()),
        gutter: 12pt,
        ..row.map(args => card_body(..args)),
      )
    })
  stack(dir: ttb, spacing: 12pt, ..rows)
})

#let takeaway(body) = block(
  width: 100%,
  inset: 12pt,
  radius: 6pt,
  fill: rgb("#c6d8d2"),
  breakable: false,
  text(size: paragraph-size, body),
)

#set page(width: 780pt, height: auto, margin: 22pt, fill: none)
#set text(font: "Avenir Next", size: paragraph-size, fill: rgb("#19324f"))
#set par(leading: 0.55em)

// === 1  A ring of minima ===
// Mexican-hat potential V = (r^2 - 1)^2 at polar coordinates (radius, theta in degrees)
#let surface-point(radius, theta-deg) = {
  let theta = theta-deg * 1deg
  (calc.sin(theta) * radius, calc.cos(theta) * radius, calc.pow(radius * radius - 1.0, 2))
}

#let figure-0 = text(fill: black, canvas(length: 1.55cm, {
  set-transform(matrix.transform-rotate-dir((2.5, 0.6, -2), (0, 1, 0.3)))
  // z must scale positive: negating it turns the hat's central bump into a pit, which
  // puts the symmetric vacuum below the broken one and points the downhill arrow uphill
  scale(x: 3, y: 3, z: 2.5)
  rotate(z: -5deg)
  translate((0, -0.02, 0))

  // Surface mesh painted from the outer ring inward; the innermost ring degenerates into
  // triangles at the apex, drawn once more to keep the apex outlines crisp.
  let (radius-max, radius-steps, angle-steps) = (1.25, 24, 84)
  let (radius-step, angle-step) = (radius-max / radius-steps, 360.0 / angle-steps)
  let row = angle-steps + 1
  let (points, quads) = ((), ())
  for radius-idx in range(radius-steps + 1) {
    points += range(row).map(idx => surface-point(radius-idx * radius-step, idx * angle-step))
  }
  for inner in range(radius-steps).rev().map(idx => idx * row) {
    quads += range(inner, inner + angle-steps).map(idx => (idx, idx + 1, idx + row + 1, idx + row))
  }
  quads += range(row, row + angle-steps).map(idx => (0, idx, idx + 1))
  let (surface-stroke, surface-fill) = (rgb("#1a1a1a") + 0.22pt, rgb("#cdd3da"))
  // One CeTZ content drawable of native polygons: a CeTZ `line` per cell compiles ~5x slower.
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

  // Axis lines centered at the origin.
  on-layer(-2, {
    let axis-color = rgb("#1f1f1f")
    set-style(stroke: axis-color + 0.22pt, mark: (
      fill: axis-color,
      stroke: axis-color,
      scale: 0.52,
      end: "stealth",
    ))
    line((-1.6, 0, 0), (1.6, 0, 0))
    line((0, -1.6, 0), (0, 1.6, 0))
    line((0, 0, 0.0), (0, 0, 1.3))
  })
  on-layer(8, {
    content((1.72, 0, 0), $phi_1$, anchor: "west")
    content((-0.7, -0.95, -0.02), $phi_2$, anchor: "north")
    content((0.02, 0.02, 1.47), $V(phi)$, anchor: "south")
  })

  // Symmetric (unstable) state at the apex and one selected minimum on the ring.
  circle(surface-point(0.0, 0.0), radius: 0.09, fill: rgb("#00008b"), stroke: none)
  circle(surface-point(1.0, 30.0), radius: 0.09, fill: rgb("#8b0000"), stroke: none)

  // Double downhill arrow sampling the surface profile at fixed bearings, lifted clear of the mesh.
  // Both bodies share one head on the middle bearing, which stops short of the red minimum.
  on-layer(9, {
    let (radius-start, radius-stop, head-length, arrow-steps) = (0.03, 0.9, 0.12, 40)
    let lifted-point(radius, theta-deg) = {
      let (coord_x, coord_y, height) = surface-point(radius, theta-deg)
      (coord_x, coord_y, height + 0.05)
    }
    let downhill-body(theta-deg) = line(
      ..range(arrow-steps + 1).map(step => lifted-point(
        radius-start + step / arrow-steps * (radius-stop - head-length / 4 - radius-start),
        theta-deg,
      )),
    )
    // stroked twice: a thick pale body, then a thin dark core to crisp the edges. The
    // bodies clear the axis mark style, which on-layer does not scope, so they end headless.
    for (paint, thickness) in ((rgb("#c4c4c4"), 1.1pt), (rgb("#575757"), 0.42pt)) {
      set-style(stroke: (paint: paint, thickness: thickness), fill: none, mark: (end: none))
      for theta in (28.8, 32.8) { downhill-body(theta) }
    }
    line(
      lifted-point(radius-stop - head-length, 30.8),
      lifted-point(radius-stop, 30.8),
      stroke: none,
      mark: (fill: rgb("#575757"), stroke: rgb("#c4c4c4") + 0.4pt, scale: 0.9, end: "stealth"),
    )
  })
}))

// === 2  Radial and angular directions ===
#let figure-1 = canvas(length: 1.63cm, {
  let (radius, radial-color, angular-color) = (2, rgb("#9c4508"), rgb("#005aa8"))
  circle((0, 0), radius: radius, stroke: rgb("#008580") + 2pt)
  circle((0, 0), radius: .07, fill: gray)
  circle((radius, 0), radius: .12, fill: radial-color)
  line((radius, 0), (radius + 1.1, 0), stroke: radial-color + 1.5pt, mark: (
    end: "stealth",
    fill: radial-color,
  ))
  draw.arc(
    (0, 0),
    radius: radius,
    start: 0deg,
    stop: 45deg,
    anchor: "origin",
    stroke: angular-color + 1.5pt,
    mark: (end: "stealth", fill: angular-color),
  )
  content(
    (radius + .15, -.15),
    text(fill: radial-color)[radial: uphill \ massive Higgs mode],
    anchor: "north-west",
  )
  content(
    (1.2, 2.15),
    text(fill: angular-color)[angular: along the valley \ massless Goldstone mode],
    anchor: "south",
  )
  content((0, -.15), [$phi = 0$: unstable peak], anchor: "north")
  content((0, -radius - .35), [$V=0$ on the ring])
})

A symmetric energy landscape can have an entire family of equally good minima. Choosing one ground state need not preserve the symmetry of the equations.
#v(14pt)
#card-grid(
  (
    [1  A ring of minima],
    figure-0,
    [The blue peak at zero field is unstable; all points around the valley have the same potential energy. The selected red point breaks the rotational symmetry of this picture.],
  ),
  (
    [2  Radial and angular directions],
    figure-1,
    [For a global continuous symmetry, angular motion along the valley gives a massless Goldstone mode. Radial motion climbs the potential and costs energy.],
  ),
)
#v(12pt)
#takeaway[*Higgs application:* in a gauge theory the would-be Goldstone modes supply longitudinal polarizations of massive gauge bosons; a radial Higgs excitation remains. The potential alone does not show the gauge-field dynamics.\ $V(phi)=lambda (abs(phi)^2-v^2)^2$, with $lambda>0$.]
