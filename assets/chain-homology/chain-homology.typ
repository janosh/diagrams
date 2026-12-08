// Ref. https://normaldeviate.wordpress.com/2012/07/01/topological-data-analysis/
#import "@preview/cetz:0.5.3": canvas, draw
#import draw: bezier, circle, content, line

#set page(width: auto, height: auto, margin: 8pt, fill: none)
#set text(size: 12pt)

#let zero-radius = 0.1

// Nested chain, cycle and boundary groups of one degree, sitting on the zero element.
#let group-stack(x, degree) = {
  let padding = 0.2
  for (name, radius, fill, label) in (
    ("C", 1.5, luma(192), $C_degree$),
    ("Z", 1, luma(160), $Z_degree$),
    ("B", 0.5, luma(128), $B_degree$),
  ) {
    circle((x, 0), anchor: "south", radius: radius, fill: fill, name: name)
    content(name + ".north", label, anchor: "north", padding: padding)
  }

  circle((x, 0), radius: zero-radius, fill: rgb("#cdd3da"), name: "zero")
  content("zero.south", $0$, anchor: "north", padding: padding)
}

#canvas({
  let spacing = 4

  for (idx, degree) in ($r+1$, $r$, $r-1$).enumerate() { group-stack(idx * spacing, degree.body) }

  for (span, label) in ($partial_(r+1)$, $partial_(r)$).enumerate() {
    let offset = span * spacing
    let midpoint = offset + 0.5 * spacing
    line((offset + zero-radius, 0), (offset + spacing - zero-radius, 0), stroke: (dash: "dashed"))
    // Z_(r+1) maps to 0 and C_(r+1) onto B_r.
    for (start-y, end, end-y) in ((2, spacing - zero-radius, 0), (3, spacing, 1)) {
      bezier(
        (offset, start-y),
        (offset + end, end-y),
        (midpoint, start-y),
        (midpoint, end-y),
        stroke: (dash: "dashed"),
      )
    }
    line(
      (offset + 1, -0.5),
      (offset + spacing - 1, -0.5),
      mark: (end: "stealth", fill: black),
      name: "boundary-map",
    )
    content("boundary-map", label, anchor: "north", padding: 0.1)
  }

  content((spacing, -1.5), anchor: "north", align(center)[
    $C_r$: $r$-chains, #h(0.5em) $Z_r = ker partial_r$: $r$-cycles \
    $B_r = im partial_(r+1)$: $r$-boundaries, #h(0.5em) $partial_r$: boundary map \
    homology group $H_r = Z_r \/ B_r$
  ])
})
