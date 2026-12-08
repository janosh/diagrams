#import "@preview/cetz:0.5.3": canvas, drawable

// === Configuration ===
#let show-grid = true // false = render single logo, true = render all in grid
#let selected = 0 // gradient index for single mode (0–5)

#let cell-size = 1.0
#let node-radius = 0.1

// === Gradient Definitions ===
// Each: (name, ((r-base, r-scale), (g-base, g-scale), (b-base, b-scale)))
#let gradients = (
  ("Brown → Orange", ((80, 160), (15, 120), (0, 15))),
  ("Blue → Magenta", ((20, 220), (80, -50), (220, 35))),
  ("Red → Gold", ((180, 75), (15, 195), (0, 10))),
  ("Emerald → Teal", ((0, 30), (80, 175), (50, 155))),
  ("Purple → Pink", ((60, 195), (10, 50), (120, 100))),
  ("Indigo → Cyan", ((25, 5), (20, 210), (100, 155))),
)

// F letter cell positions (col, row), from the top bar down to the baseline
#let f-cells = (
  range(4).map(col => (col, 5)) // top bar
    + ((0, 4),) // stem
    + range(3).map(col => (col, 3)) // middle bar
    + range(3).rev().map(row => (0, row)) // stem down to the baseline
)

// x letter diamond offsets from center — inner (full) and outer tips (truncated)
#let x-inner = ((0, 0), (1, 1), (2, 2), (-1, 1), (-2, 2), (1, -1), (2, -2), (-1, -1), (-2, -2))
#let x-tips = ((3, 3), (-3, 3), (3, -3), (-3, -3))

// === Render one Fx logo with a given gradient ===
#let render-fx(grad, scale: 1cm) = {
  let ratio = scale / 1cm
  let (red, green, blue) = grad

  let stroke-at((x, y), thickness) = {
    let fraction = calc.clamp((x + 0.4 * y) / 11, 0, 1)
    let channel(base, slope) = calc.clamp(calc.floor(base + fraction * slope), 0, 255)
    (paint: rgb(channel(..red), channel(..green), channel(..blue)), thickness: thickness * ratio)
  }

  let half-diag = 0.75 * cell-size // diamond center-to-tip distance
  let x-cx = 6.8 * cell-size
  let x-cy = 3 * half-diag // flat bottom of the truncated x aligns with the F baseline

  // Four corners in order around the cell plus a center node, joined by sides and both diagonals.
  let cells = f-cells.map(((col, row)) => {
    let (x0, y0) = (col * cell-size, row * cell-size)
    let (x1, y1) = (x0 + cell-size, y0 + cell-size)
    (((x0, y0), (x1, y0), (x1, y1), (x0, y1)), (x0 + cell-size / 2, y0 + cell-size / 2))
  })
  for (ox, oy) in x-inner {
    let (cx, cy) = (x-cx + ox * half-diag, x-cy + oy * half-diag)
    cells.push((
      ((cx, cy + half-diag), (cx + half-diag, cy), (cx, cy - half-diag), (cx - half-diag, cy)),
      (cx, cy),
    ))
  }
  let (edges, nodes) = ((), ())
  for ((c0, c1, c2, c3), center) in cells {
    edges += ((c0, c1), (c1, c2), (c2, c3), (c3, c0), (c0, c2), (c1, c3))
    nodes += (c0, c1, c2, c3, center)
  }
  // Truncated tip diamonds: remove outward vertex (top for upper, bottom for lower)
  for (ox, oy) in x-tips {
    let (cx, cy) = (x-cx + ox * half-diag, x-cy + oy * half-diag)
    let kept = (cx, cy - if oy > 0 { half-diag } else { -half-diag })
    let (right, left) = ((cx + half-diag, cy), (cx - half-diag, cy))
    edges += ((right, kept), (kept, left), (left, right), ((cx, cy), kept))
    nodes += (right, left, (cx, cy), kept)
  }

  // Raw drawables in one element (per-element CeTZ overhead would dominate), edges first under nodes
  let edge(((x0, y0), (x1, y1))) = {
    let stroke = stroke-at(((x0 + x1) / 2, (y0 + y1) / 2), 1.5pt)
    drawable.line-strip(((x0, y0), (x1, y1)), stroke: stroke)
  }
  let disc = drawable.ellipse.with(fill: white)
  let node(pos) = disc(..pos, 0, node-radius, node-radius, stroke: stroke-at(pos, 3pt))
  let drawables = edges.map(edge) + nodes.map(node)
  canvas(length: scale, (
    ctx => (ctx: ctx, drawables: drawable.apply-transform(ctx.transform, drawables)),
  ))
}

// === Output ===
#set page(width: auto, height: auto, margin: if show-grid { 12pt } else { 8pt }, fill: none)
#set text(size: 12pt)

#if show-grid {
  grid(
    columns: 3,
    column-gutter: 20pt,
    row-gutter: 12pt,
    ..gradients.map(((name, grad)) => stack(
      dir: ttb,
      spacing: 6pt,
      render-fx(grad, scale: 0.5cm),
      align(center, text(weight: "bold", name)),
    ))
  )
} else {
  render-fx(gradients.at(selected).at(1))
}
