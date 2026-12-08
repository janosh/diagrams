#import "@preview/cetz:0.5.3": canvas, draw
#import draw: bezier, circle, content, line, set-style

#set page(width: auto, height: auto, margin: 8pt, fill: none)
#set text(size: 12pt)

// Darker than Typst red so the heat-input label stays legible on both page themes.
#let red = rgb("#d62d20")
#let (V, p) = (9, 6)

#canvas({
  // must live inside the canvas; at document level Typst prints the returned closure
  set-style(line: (mark: (scale: .5)))

  for (end, label) in (((0, p), [pressure $p$]), ((V, 0), [volume $V$])) {
    line((0, 0), end, mark: (end: "stealth", fill: black), name: "axis")
    content((rel: (0.1, 0), to: "axis.end"), label, anchor: "west")
  }

  let (p-min, p-max) = (0.2 * p, 0.9 * p)
  let (V-min, V-max) = (0.2 * V, 0.9 * V)

  // Dashed guides from each axis to the cycle's extreme pressures and volumes.
  for (start, end, label-pos, label) in (
    ((0, p-max), (V-min, p-max), (-0.5, p-max), $p_"max"$),
    ((V-min, 0), (V-min, p-max), (V-min, -0.5), $V_"min"$),
    ((0, p-min), (V-max, p-min), (-0.5, p-min), $p_"min"$),
    ((V-max, 0), (V-max, p-min), (V-max, -0.5), $V_"max"$),
  ) {
    line(start, end, stroke: (dash: "dashed", thickness: 0.8pt))
    content(label-pos, label)
  }

  // cycle states 1-4 and where each number sits relative to its dot
  let points = (
    a: ((V-min, p-max), "south", (bottom: 5pt)),
    b: ((V-max, 0.5 * p), "west", (left: 5pt)),
    c: ((V-max, p-min), "north-west", (left: 5pt)),
    d: ((V-min, 0.45 * p), "east", (right: 5pt)),
  )
  for (name, (pos, ..)) in points { circle(pos, radius: 3pt, fill: black, name: name) }
  for (idx, (name, (_, anchor, padding))) in points.pairs().enumerate(start: 1) {
    content(name, str(idx), anchor: anchor, padding: padding)
  }

  let path-style = (
    mark: (end: "stealth", fill: rgb("#00008b"), scale: .5),
    stroke: (paint: rgb("#00008b"), thickness: 1.5pt),
  )
  // adiabat labels sit just below the midpoint of their two end states, which leaves them
  // just above each sagging curve, with the process named on top
  let adiabat-label(from, to, name) = content(
    (rel: (0, -0.35), to: (from, 50%, to)),
    text(fill: blue.darken(25%), align(center)[#name\ $Delta Q = 0$]),
    anchor: "south",
    padding: (bottom: 5pt),
  )

  // 1 -> 2 adiabatic expansion
  bezier("a", "b", (rel: (-5, 1), to: "b"), ..path-style)
  adiabat-label("a", "b", [adiabatic expansion])

  // 2 -> 3 isochoric heat rejection
  line("b", "c", ..path-style, name: "path-bc")
  content(
    (rel: (0.1, 0), to: "path-bc"),
    text(fill: blue.darken(5%))[heat out\ $arrow.double.r Q_"out"$],
    anchor: "west",
  )

  // 3 -> 4 adiabatic compression
  bezier("c", "d", (rel: (2.4, -1.3), to: "d"), ..path-style)
  adiabat-label("c", "d", [adiabatic compression])

  // 4 -> 1 isochoric heat addition
  line("d", "a", ..path-style, name: "path-da")
  content(
    (rel: (-0.1, 0), to: "path-da"),
    align(right, text(fill: red)[heat in\ $Q_"in" arrow.double.r$]),
    anchor: "east",
  )
})
