#import "@preview/cetz:0.5.3": canvas, decorations, draw
#import draw: circle, content, line

#set page(width: auto, height: auto, margin: 8pt, fill: none)
#set text(size: 22pt)

#let lepton = rgb("#1c62b0")
#let photon = rgb("#d9480f")
#let quark = rgb("#2b8a3e")
#let gluon = rgb("#8e3fae")
#let ink = rgb("#222831")

#let weight = 2.6pt

// Straight fermion line with an arrowhead at its midpoint. `reverse` flips the arrow
// against the drawing direction (antiparticle lines run backwards in time).
#let fermion(from, to, color, reverse: false) = {
  line(from, to, stroke: color + weight)
  let (tail, head) = if reverse { (to, from) } else { (from, to) }
  line(
    (tail, 50%, head),
    ((tail, 50%, head), 0.24, head),
    stroke: color + weight,
    mark: (end: "stealth", fill: color, scale: 1.3, stroke: (join: "miter")),
  )
}

#let vertex(pos) = circle(pos, radius: .11, fill: ink, stroke: none)

#canvas(length: 1cm, {
  let (e-vertex, q-vertex) = ((-1.15, 0), (1.05, 0)) // annihilation and pair-creation vertices
  let (e-minus, e-plus) = ((-2.6, 2.2), (-2.6, -2.2))
  let (q-end, qbar-end) = ((2.45, 2.25), (2.45, -2.2))
  let g-vertex = (q-vertex, 50%, q-end) // gluon emission vertex halfway along the outgoing quark
  let g-end = (3.4, 0.7)

  // incoming leptons: e- flows into the vertex, e+ arrow points back out of it
  fermion(e-minus, e-vertex, lepton)
  fermion(e-plus, e-vertex, lepton, reverse: true)

  // virtual photon
  decorations.wave(line(e-vertex, q-vertex), amplitude: .22, segments: 4, stroke: photon + weight)

  // outgoing quark (arrow away from vertex) and antiquark (arrow back toward it)
  fermion(q-vertex, g-vertex, quark)
  fermion(g-vertex, q-end, quark)
  fermion(q-vertex, qbar-end, quark, reverse: true)

  // radiated gluon
  decorations.coil(
    line(g-vertex, g-end),
    amplitude: .3,
    segments: 4,
    factor: 130%,
    stroke: gluon + weight,
  )

  for pos in (e-vertex, q-vertex, g-vertex) { vertex(pos) }

  // particle labels: name in words, then symbol
  let named(color, name, symbol) = text(fill: color)[#text(size: 18pt, name) #symbol]
  content((rel: (-0.05, 0.38), to: e-minus), named(lepton)[electron][$e^-$], anchor: "south")
  content((rel: (-0.05, -0.38), to: e-plus), named(lepton)[positron][$e^+$], anchor: "north")
  content((0, 0.42), text(fill: photon, $gamma^*$), anchor: "south")
  content(
    (0, -0.45),
    text(fill: photon, size: 18pt, align(center)[virtual \ photon]),
    anchor: "north",
  )
  content((rel: (0.1, 0.38), to: q-end), named(quark)[quark][$q$], anchor: "south")
  content(
    (rel: (0.1, -0.38), to: qbar-end),
    named(quark)[antiquark][$overline(q)$],
    anchor: "north",
  )
  content((rel: (0.3, 0), to: g-end), named(gluon)[gluon][$g$], anchor: "west")

  // time arrow
  let y-time = -3.55
  line(
    (-1.4, y-time),
    (1.4, y-time),
    stroke: ink + 1.6pt,
    mark: (end: "stealth", fill: ink, scale: 0.9),
  )
  content((1.6, y-time), text(size: 18pt, fill: ink)[time $t$], anchor: "west")
})
