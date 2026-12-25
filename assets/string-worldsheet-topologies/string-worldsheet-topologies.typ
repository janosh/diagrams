#import "@preview/cetz:0.5.3": canvas, draw

// Card with the drawing scaled to its width. Measure first: scaling to a length would wrap wide ones.
#let card(title, body, caption) = block(
  width: 100%,
  inset: 12pt,
  radius: 8pt,
  fill: rgb("#cdd3da"),
)[
  #text(size: 16pt, weight: "bold", title)
  #v(8pt)
  #layout(size => {
    let drawing = text(size: 12pt, body)
    std.scale(size.width / measure(drawing).width * 100%, reflow: true, drawing)
  })
  #v(7pt)
  #caption
]

// Rows of cards whose widths follow the drawings' aspect ratios, so drawings in a row are equally tall
#let card-grid(columns: 2, ..cards) = layout(size => stack(
  spacing: 12pt,
  ..cards
    .pos()
    .chunks(columns)
    .map(row => {
      let ratios = row.map(((_, body, _)) => {
        let (width, height) = measure(text(size: 12pt, body))
        width / height
      })
      // width left for drawings after 24pt padding per card and 12pt gutters
      let available = size.width + 12pt - 36pt * row.len()
      let columns = ratios.map(ratio => 24pt + available * ratio / ratios.sum())
      grid(columns: columns, gutter: 12pt, ..row.map(args => card(..args)))
    }),
))

#let takeaway = block.with(width: 100%, inset: 12pt, radius: 6pt, fill: rgb("#c6d8d2"))

#set page(width: 780pt, height: auto, margin: 22pt, fill: none)
#set text(font: "Avenir Next", size: 14pt, fill: rgb("#19324f"))
#set par(leading: 0.55em)

#let worldsheet(kind) = canvas(
  length: if kind == "sphere" { 2.9cm } else { 3.35cm },
  {
    let (blue, teal, radius) = (rgb("#377db5"), rgb("#008580"), 1.65)
    if kind == "sphere" {
      draw.circle((0, 0), radius: radius, fill: rgb("#bfd0de"), stroke: blue + 1pt)
      // Equator: dashed back half, solid front half.
      for (start, stroke) in ((0deg, (paint: blue, dash: "dashed")), (180deg, blue + 1pt)) {
        draw.arc(
          (0, 0),
          radius: (radius, .5),
          start: start,
          stop: start + 180deg,
          anchor: "origin",
          stroke: stroke,
        )
      }
    } else if kind == "torus" {
      draw.boolean(
        draw.circle((0, 0), radius: (2, 1.3)),
        draw.circle((0, .1), radius: (.85, .4)),
        fill: rgb("#bfd0de"),
        stroke: blue + 1pt,
      )
      draw.arc(
        (0, -.1),
        radius: (.9, .6),
        start: 15deg,
        stop: 165deg,
        anchor: "origin",
        stroke: blue + 1pt,
      )
    } else {
      // Teal outlines are worldsheet boundaries.
      let style = (fill: rgb("#bfd5cc"), stroke: teal + 2pt)
      if kind == "disk" {
        draw.circle((0, 0), radius: radius, ..style)
        draw.content((0, 0), [one boundary])
      } else {
        draw.boolean(draw.circle((0, 0), radius: radius), draw.circle((0, 0), radius: .8), ..style)
      }
    }
    let (genus, boundaries) = (sphere: (0, 0), torus: (1, 0), disk: (0, 1), annulus: (0, 2)).at(
      kind,
    )
    draw.content((0, -2.15), $g=#genus, b=#boundaries, chi=#(2 - 2 * genus - boundaries)$)
  },
)

A moving string sweeps out a two-dimensional worldsheet. Perturbation theory sums over surface topologies; adding a handle or a boundary changes the contribution.
#v(14pt)
#card-grid(
  (
    [Closed sector: sphere],
    worldsheet("sphere"),
    [No handles and no boundaries. External closed-string insertions would be marked points on this surface; none are drawn here.],
  ),
  (
    [Closed sector: torus],
    worldsheet("torus"),
    [Add one handle to obtain the next closed-string loop topology. The central opening is a handle, not a boundary edge.],
  ),
  (
    [Open sector: disk],
    worldsheet("disk"),
    [The edge is a true worldsheet boundary, traced by open-string endpoints. The interior is a two-dimensional surface.],
  ),
  (
    [Open sector: annulus],
    worldsheet("annulus"),
    [Add a second boundary. The annulus is topologically a cylinder; its inner rim is a boundary, not a handle.],
  ),
)
#v(12pt)
#takeaway[*Count handles and boundary components:* $chi=2-2g-b$ for a connected orientable surface. $g$ is genus (handle count); $b$ counts boundaries. Shown are unpunctured oriented topologies; nonorientable surfaces are outside this comparison.]
