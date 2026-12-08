// Spherical geometry based on Juan Falgueras-Cano's volume-element illustration.
#import "@preview/cetz:0.5.3": canvas, draw
#import draw: arc, circle, content, line, merge-path, on-xy, on-xz, rect, rotate, scope

#let ink = rgb("172b4d")
#let muted = rgb("64748b")
#let blue = rgb("2563eb")
#let teal = rgb("0f766e")
#let amber = rgb("b45309")
#let guide = rgb("cbd5e1")
#set page(width: 1000pt, height: auto, margin: 28pt, fill: none)
#set text(font: "Avenir Next", size: 14pt, fill: ink)
#set par(leading: .45em, spacing: 0pt)

#let arrow(paint) = (end: "stealth", fill: paint, stroke: none, length: 5pt, width: 3.5pt)
#let axis-stroke = (paint: muted, thickness: .7pt)
#let card(title, mapping, artwork, factors, result, caption) = block(
  width: 100%,
  inset: 16pt,
  radius: 10pt,
  stroke: rgb("e2e8f0") + .7pt,
  fill: rgb("f8fafc"),
  breakable: false,
)[
  #text(size: 21pt, weight: "bold", title)
  #v(9pt)
  #box(height: 54pt, width: 100%)[#align(center + horizon, text(size: 18pt, mapping))]
  #v(6pt)
  #box(height: 220pt, width: 100%)[
    #align(center + horizon, layout(size => {
      let artwork = text(size: 14pt, artwork)
      let bounds = measure(artwork)
      let factor = calc.min(size.width / bounds.width, 210pt / bounds.height)
      std.scale(factor * 100%, reflow: true, artwork)
    }))
  ]
  #v(8pt)
  #align(center, text(size: 18pt, factors))
  #v(11pt)
  #block(width: 100%, inset: 10pt, radius: 6pt, fill: rgb("e8eef8"))[
    #align(center, text(size: 24pt, result))
  ]
  #v(11pt)
  #box(height: 100pt, width: 100%)[#text(size: 17pt, caption)]
]

// theta is colatitude from +z; phi is azimuth in the xy plane.
#let spherical(radius, theta, phi) = (
  radius * calc.sin(theta) * calc.cos(phi),
  radius * calc.sin(theta) * calc.sin(phi),
  radius * calc.cos(theta),
)
// Draw an edge along one changing spherical coordinate: radius, theta or phi.
#let edge(start, end, ..style) = {
  let (radius, theta, phi) = start
  if radius != end.at(0) {
    line(spherical(..start), spherical(..end), ..style)
  } else {
    let polar = theta != end.at(1)
    scope({
      if polar { rotate(z: phi) }
      let plane = if polar { on-xz } else { on-xy.with(z: radius * calc.cos(theta)) }
      plane({
        arc(
          (0, 0),
          radius: if polar { radius } else { radius * calc.sin(theta) },
          start: if polar { 90deg - theta } else { phi },
          stop: if polar { 90deg - end.at(1) } else { end.at(2) },
          anchor: "origin",
          ..style,
        )
      })
    })
  }
}
// Edge color by the coordinate that changes along it: r (teal), theta (amber) or phi (blue).
#let edge-paint(start, end) = if start.at(0) != end.at(0) {
  teal
} else if start.at(1) != end.at(1) {
  amber
} else {
  blue
}

// === Linear scaling: the original square example ===
#let linear-artwork = canvas(length: 1cm, {
  let (scaled-x, scaled-side) = (3, 2)
  for (origin-x, side, horizontal, vertical, label) in (
    (0, 1, $u$, $v$, $"unit area"$),
    (scaled-x, scaled-side, $x$, $y$, $"scaled area"$),
  ) {
    let extent = side + .3
    line((origin-x - .2, 0), (origin-x + extent, 0), stroke: axis-stroke, mark: arrow(muted))
    line((origin-x, -.2), (origin-x, extent), stroke: axis-stroke, mark: arrow(muted))
    content((origin-x + extent, -.18), horizontal, anchor: "north", padding: 0)
    content((origin-x - .18, extent - .5), vertical, anchor: "east", padding: 0)
    rect((origin-x, 0), (rel: (side, side)), fill: blue.transparentize(88%), stroke: blue + 1.3pt)
    content((origin-x + side / 2, side / 2), text(blue)[$#(side * side)$])
    content((origin-x + side / 2, side + .4), label, anchor: "south")
  }
  line((1.45, .65), (2.5, .65), stroke: ink + .9pt, mark: arrow(ink))
  content((1.97, .92), $f$, anchor: "south")
  let scaled-right = scaled-x + scaled-side
  line((scaled-x, -.5), (scaled-right, -.5), stroke: teal + 1.2pt, mark: (
    start: arrow(teal).end,
    ..arrow(teal),
  ))
  content((scaled-x + scaled-side / 2, -.7), text(teal)[$2 dif u$], anchor: "north")
  line((scaled-right + .5, 0), (rel: (0, scaled-side)), stroke: blue + 1.2pt)
  content((scaled-right + .7, scaled-side / 2), text(blue)[$2 dif v$], anchor: "west")
})

// === Polar coordinates: a curved area cell ===
#let polar-point(radius, phi) = (radius * calc.cos(phi), radius * calc.sin(phi))
#let polar-artwork = canvas(length: 1cm, {
  let (radius-min, radius-max) = (2, 2.8)
  let (phi-min, phi-max) = (25deg, 58deg)
  line((0, 0), (3.4, 0), stroke: axis-stroke, mark: arrow(muted), name: "x-axis")
  line((0, 0), (0, 3.1), stroke: axis-stroke, mark: arrow(muted), name: "y-axis")
  content((rel: (.1, 0), to: "x-axis.end"), $x$, anchor: "west")
  content((rel: (0, .1), to: "y-axis.end"), $y$, anchor: "south")
  merge-path(close: true, fill: blue.transparentize(87%), stroke: none, {
    line(polar-point(radius-min, phi-min), polar-point(radius-max, phi-min))
    arc((0, 0), radius: radius-max, start: phi-min, stop: phi-max, anchor: "origin")
    line(polar-point(radius-max, phi-max), polar-point(radius-min, phi-max))
    arc((0, 0), radius: radius-min, start: phi-max, stop: phi-min, anchor: "origin")
  })
  for phi in (phi-min, phi-max) {
    line((0, 0), polar-point(radius-min, phi), stroke: (
      paint: guide,
      dash: "dashed",
      thickness: .6pt,
    ))
    line(polar-point(radius-min, phi), polar-point(radius-max, phi), stroke: teal + 1.6pt)
  }
  for radius in (radius-min, radius-max) {
    arc(
      (0, 0),
      radius: radius,
      start: phi-min,
      stop: phi-max,
      anchor: "origin",
      stroke: blue + 1.6pt,
    )
  }
  line((0, 0), polar-point(radius-min, phi-max), stroke: muted + .8pt)
  content(polar-point(1.2, phi-max), $r$, anchor: "east", padding: .12)
  let point = polar-point(radius-min, phi-min)
  let foot = (point.at(0), 0)
  line((0, 0), foot, stroke: muted + .9pt)
  line(foot, point, stroke: (paint: muted, dash: "dotted", thickness: .7pt))
  circle(point, radius: .045, fill: ink, stroke: none)
  content(point, $P$, anchor: "south-east", padding: .08)
  content((point.at(0) / 2, 0), text(muted)[$x$], anchor: "north", padding: .12)
  content((point.at(0), point.at(1) / 2), text(muted)[$y$], anchor: "east", padding: .1)
  arc((0, 0), radius: .65, start: 0deg, stop: phi-min, anchor: "origin", stroke: amber + .9pt)
  content(polar-point(.9, phi-min / 2), text(amber)[$phi$], padding: 0)
  content(polar-point(2.4, phi-min), text(teal)[$dif r$], anchor: "north", padding: .2)
  content(
    polar-point(radius-max, (phi-min + phi-max) / 2),
    text(blue)[$r dif phi$],
    anchor: "south-west",
    padding: .18,
  )
  arc((0, 0), radius: 1.5, start: phi-min, stop: phi-max, anchor: "origin", stroke: amber + .9pt)
  content(polar-point(1.25, (phi-min + phi-max) / 2), text(amber)[$dif phi$], padding: 0)
})

// === Spherical coordinates: an enlarged local volume cell ===
#let spherical-artwork = canvas(length: 1cm, {
  let (radius-min, radius-max) = (2.3, 3.1)
  let (theta-min, theta-max) = (45deg, 75deg)
  let (phi-min, phi-max) = (42deg, 78deg)
  let ring-corners = (
    (radius-max, theta-min, phi-max),
    (radius-max, theta-max, phi-max),
    (radius-min, theta-max, phi-max),
    (radius-min, theta-max, phi-min),
    (radius-min, theta-min, phi-min),
    (radius-max, theta-min, phi-min),
  )
  // closed loop of consecutive corner pairs
  let ring = ring-corners.zip(ring-corners.slice(1) + (ring-corners.first(),))
  let far-corner = (radius-min, theta-min, phi-max)
  let near-corner = (radius-max, theta-max, phi-min)
  scope({
    rotate(x: -80deg)
    rotate(z: -120deg)
    merge-path(close: true, fill: blue.transparentize(90%), stroke: none, {
      for (start, end) in ring { edge(start, end) }
    })
    // All radial construction rays meet at the sphere's center, the coordinate origin.
    for point in (ring-corners.at(4), far-corner, ring-corners.at(2), ring-corners.at(3)) {
      line((0, 0, 0), spherical(..point), stroke: (paint: guide, dash: "dotted", thickness: .7pt))
    }
    // Hidden edges meeting at the far corner, dashed and faded.
    for end in (ring-corners.at(0), ring-corners.at(4), ring-corners.at(2)) {
      let paint = edge-paint(far-corner, end).transparentize(55%)
      edge(far-corner, end, stroke: (paint: paint, dash: "dashed", thickness: 1pt))
    }
    for (idx, (start, end)) in ring.enumerate() {
      edge(start, end, stroke: edge-paint(start, end) + 1.6pt)
      if calc.odd(idx) { edge(start, near-corner, stroke: edge-paint(start, near-corner) + 1.6pt) }
    }
    content(spherical(2.7, theta-min, phi-min), text(teal)[$dif r$], anchor: "east", padding: .2)
    content(
      spherical(radius-max, 60deg, phi-max),
      text(amber)[$r dif theta$],
      anchor: "west",
      padding: .2,
    )
    content(
      spherical(radius-min, theta-max, 60deg),
      text(blue)[$r sin theta dif phi$],
      anchor: "north",
      padding: .25,
    )
    content(spherical(2.7, 59deg, 58deg), text(ink)[$dif V$], padding: 0)
    content(spherical(1.3, theta-min, phi-min), text(muted)[$r$], anchor: "east", padding: .1)
  })
  circle((0, 0), radius: .035, fill: muted, stroke: none)
  content((0, 0), text(muted)[$O$], anchor: "north-east", padding: .1)
})

#text(size: 32pt, weight: "bold")[Change of variables]
#v(7pt)
#text(
  size: 16pt,
  fill: muted,
)[The Jacobian measures how a tiny coordinate cell changes area or volume.]
#v(18pt)
#block(width: 100%, inset: 14pt, radius: 8pt, fill: rgb("edf3fa"))[
  #align(center, text(size: 24pt)[$
    integral_(f(U)) g(bold(x)) dif bold(x)
    = integral_U g(f(bold(u))) abs(det J_f (bold(u))) dif bold(u)
  $])
]
#v(18pt)
#grid(
  columns: (1fr, 1fr, 1fr),
  gutter: 14pt,
  card(
    [Linear scaling],
    [$x = 2u, quad y = 2v$],
    linear-artwork,
    [#text(teal)[$2$] $times$ #text(blue)[$2$] $= abs(det J_f) = 4$],
    [$dif A = 4 dif u dif v$],
    [Each side doubles, so area grows by four. Reflecting one axis gives $det J_f = -4$; the area factor stays $4$.],
  ),
  card(
    [Polar coordinates],
    [$x = r cos phi, quad y = r sin phi$],
    polar-artwork,
    [#text(teal)[$1$] $times$ #text(blue)[$r$] $= abs(det J_f) = r$],
    [$dif A = r dif r dif phi$],
    [The angular side is arc length $r dif phi$. Multiply it by the radial thickness $dif r$ to get the area element.],
  ),
  card(
    [Spherical coordinates],
    [$x = r sin theta cos phi$ #linebreak() $y = r sin theta sin phi, quad z = r cos theta$],
    spherical-artwork,
    [#text(teal)[$1$] $times$ #text(amber)[$r$] $times$ #text(
        blue,
      )[$r sin theta$] $= r^2 sin theta$],
    [$dif V = r^2 sin theta dif r dif theta dif phi$],
    [Meridians have radius $r$; latitude circles have radius $r sin theta$. Their arc lengths supply the two angular factors.],
  ),
)
#v(17pt)
#grid(
  columns: (1fr, 1fr),
  gutter: 25pt,
  text(
    size: 15pt,
  )[*Use the absolute determinant.* Orientation can flip; an area or volume measure stays nonnegative. The map $f$ is one-to-one on $U$.],
  text(
    size: 15pt,
    fill: muted,
  )[Angles are in radians; $theta$ is measured from $+z$. Cells are enlarged for clarity; labeled lengths describe the infinitesimal limit.],
)
