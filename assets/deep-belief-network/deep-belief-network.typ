#import "@preview/cetz:0.5.3": canvas, draw
#import draw: circle, content, line, rect
#set page(width: 540pt, height: auto, margin: 20pt, fill: none)
#set text(font: "Avenir Next", size: 14pt, fill: rgb("#19324f"))
#set par(leading: 0.55em)
#show math.equation: set text(size: 14pt)

// Hinton et al. (2006): https://www.cs.toronto.edu/~hinton/absps/fastnc.pdf
#align(center)[#canvas(length: 1pt, {
  let (gap, radius, top, mid, bottom) = (70, 13, 0, -80, -180)
  rect((-26, top + 28), (166, mid - 28), radius: 8pt, fill: rgb("#cdd3da"), stroke: none)
  // Nine undirected edges in the top RBM, nine downward generative edges below it.
  for upper in range(3) {
    for lower in range(3) {
      line((upper * gap, top - radius), (lower * gap, mid + radius), stroke: rgb("#60768c") + 0.8pt)
      // end on each node's rim along the edge so the three heads per node fan out instead of stacking
      let (dx, dy) = ((lower - upper) * gap, bottom - mid)
      let length = calc.norm(dx, dy)
      let (ux, uy) = (dx / length * radius, dy / length * radius)
      line(
        (upper * gap + ux, mid + uy),
        (lower * gap - ux, bottom - uy),
        stroke: rgb("#0b5fa5") + 0.8pt,
        mark: (end: "stealth", fill: rgb("#0b5fa5"), scale: 0.55),
      )
    }
  }
  for (height, label, fill) in (
    (top, [hidden \ $h_2$], rgb("#b9c7d9")),
    (mid, [hidden \ $h_1$], rgb("#b9c7d9")),
    (bottom, [visible \ $x$], rgb("#c6d8d2")),
  ) {
    content((-56, height), align(center, label))
    for idx in range(3) {
      circle((idx * gap, height), radius: radius, fill: fill, stroke: rgb("#19324f") + 0.9pt)
    }
  }
  for (height, title, body) in (
    (-35, [Undirected top pair], [Restricted Boltzmann machine (RBM) prior: $p(h_1,h_2)$]),
    (-155, [Downward generation], [Conditional model: $p(x | h_1)$]),
  ) {
    content(
      (205, height),
      block(width: 215pt)[#text(size: 16pt, weight: "bold", title) #v(6pt) #body],
      anchor: "west",
      padding: 0pt,
    )
  }
})]
#v(12pt)
#align(center, block(
  inset: (x: 12pt, y: 8pt),
  radius: 5pt,
  fill: rgb("#cdd3da").transparentize(65%),
  breakable: false,
)[
  $p(x,h_1,h_2) = p(h_1,h_2) p(x | h_1)$
])
