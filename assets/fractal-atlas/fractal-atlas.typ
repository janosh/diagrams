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

// Unit steps for the square and hexagonal lattice headings.
#let square-steps = ((1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0))
#let hexagonal-steps = (
  (1.0, 0.0),
  (0.5, calc.sqrt(3.0) / 2.0),
  (-0.5, calc.sqrt(3.0) / 2.0),
  (-1.0, 0.0),
  (-0.5, -calc.sqrt(3.0) / 2.0),
  (0.5, -calc.sqrt(3.0) / 2.0),
)
// Equal-width panels retain their natural aspect ratios.
#let stage-panels(panel-size, stages, draw-stage) = grid(
  columns: stages.len(),
  column-gutter: 14pt,
  row-gutter: 6pt,
  ..stages.map(order => box(width: panel-size, align(center + horizon, draw-stage(order)))),
  ..stages.map(order => align(center, text(size: label-size)[$n = #order$])),
)
#let curve-stages(panel-size, stages, steps, rules, axiom, drawing-symbols) = {
  let draw-stage(order) = {
    // Repeatedly replace symbols to build the curve path.
    let pattern = regex(rules.keys().join("|"))
    let path = axiom
    for _ in range(order) { path = path.replace(pattern, matched => rules.at(matched.text)) }

    // Follow the path: drawing symbols advance one unit; + and - turn one heading.
    let (x-pos, y-pos, direction) = (0.0, 0.0, 0)
    let points = ((x-pos, y-pos),)
    for symbol in path {
      if symbol in drawing-symbols {
        let (delta-x, delta-y) = steps.at(direction)
        x-pos += delta-x
        y-pos += delta-y
        points.push((x-pos, y-pos))
      } else if symbol == "+" {
        direction = calc.rem(direction + 1, steps.len())
      } else if symbol == "-" {
        direction = calc.rem(direction - 1 + steps.len(), steps.len())
      }
    }

    // Fit the path's bounds to the panel while preserving its aspect ratio. Native curves, since
    // laying out thousands of CeTZ segments takes seconds.
    let (xs, ys) = (points.map(point => point.at(0)), points.map(point => point.at(1)))
    let (x-min, y-max) = (calc.min(..xs), calc.max(..ys))
    let unit = panel-size / calc.max(calc.max(..xs) - x-min, y-max - calc.min(..ys), 1.0)
    let (first, ..rest) = points.map(((x, y)) => ((x - x-min) * unit, (y-max - y) * unit))
    // Early stages read thicker; dense stages stay fine.
    let thickness = calc.max(0.45pt, calc.min(0.75pt, 3.2pt / calc.sqrt(points.len() - 1)))
    let stroke = (paint: black, thickness: thickness, join: "round", cap: "round")
    curve(stroke: stroke, curve.move(first), ..rest.map(curve.line))
  }

  stage-panels(panel-size, stages, draw-stage)
}

// === Dragon Curve ===
#let figure-0 = curve-stages(2cm, (5, 9, 13), square-steps, ("X": "X+YF+", "Y": "-FX-Y"), "FX", "F")

// === Koch Curve ===
#let figure-1 = curve-stages(7.9cm, (2, 3, 4), hexagonal-steps, ("F": "F+F--F+F"), "F", "F")

// === 3  Gosper Curve ===
#let figure-2 = curve-stages(
  2cm,
  (1, 2, 3),
  hexagonal-steps,
  ("A": "A-B--B+A++AA+B-", "B": "+A-BB--B-A++A+B"),
  "A",
  "AB",
)

// === 4  Sierpiński Arrowhead Curve ===
// Even orders keep the same triangle orientation.
#let figure-3 = curve-stages(
  2.35cm,
  (2, 4, 6),
  hexagonal-steps,
  ("A": "B-A-B", "B": "A+B+A"),
  "A",
  "AB",
)

// === 5  Sierpiński Carpet ===
#let figure-4 = [
  #let panel-size = 3.5cm

  // Holes as (x, y, side): cut out the center of a 3×3 split and recurse into the other eight.
  #let carpet-holes(size, x, y) = {
    let third = calc.quo(size, 3)
    ((x + third, y + third, third),)
    if third > 1 {
      for idx in range(9).filter(idx => idx != 4) {
        carpet-holes(third, x + calc.rem(idx, 3) * third, y + calc.quo(idx, 3) * third)
      }
    }
  }

  // The square minus its holes under the even-odd rule, one native curve since thousands of CeTZ
  // cells are slow to lay out. The black stroke trims each hole by 0.15pt per side so the finest
  // walls keep a visible weight.
  #let draw-stage(order) = {
    let size = calc.pow(3, order)
    let unit = panel-size / size
    let squares = ((0, 0, size), ..carpet-holes(size, 0, 0)).map(((x, y, side)) => {
      let (left, top, right, bottom) = (x, y, x + side, y + side).map(value => value * unit)
      let corners = ((right, top), (right, bottom), (left, bottom))
      (curve.move((left, top)), ..corners.map(curve.line), curve.close(mode: "straight"))
    })
    curve(fill: black, fill-rule: "even-odd", stroke: black + 0.3pt, ..squares.flatten())
  }

  #stage-panels(panel-size, (2, 3, 4), draw-stage)
]

// === 6  Eisenstein ===
#let figure-5 = [
  #let panel-size = 3.5cm
  // Complex arithmetic for the Eisenstein lattice construction.
  #let complex-multiply(left, right) = (
    left.at(0) * right.at(0) - left.at(1) * right.at(1),
    left.at(0) * right.at(1) + left.at(1) * right.at(0),
  )

  #let complex-from-angle(angle) = (calc.cos(angle), calc.sin(angle))
  #let omega = complex-from-angle(2.0 * calc.pi / 3.0)

  #let eisenstein-vertices = ((0.0, 0.0), (1.0, 0.0), omega, complex-multiply(omega, omega))

  // Grow the seed vertices (paper §2.1) for stages >= 2, then undo the last generation's rotation.
  #let eisenstein-positions(stage) = {
    let positions = eisenstein-vertices
    for generation in range(2, stage + 1) {
      let spacing = calc.pow(2, generation - 1)
      let rotation = complex-from-angle((generation - 1) * calc.pi / 3.0)
      let next-positions = ()
      for vertex in eisenstein-vertices {
        let shift = complex-multiply(rotation, vertex).map(value => spacing * value)
        for position in positions {
          next-positions.push(position.zip(shift).map(((pos, delta)) => pos + delta))
        }
      }
      positions = next-positions
    }
    let negative-rotation = complex-from-angle((stage - 1) * calc.pi / 3.0).map(value => (
      -1.0 * value
    ))
    positions.map(point => complex-multiply(negative-rotation, point))
  }

  #let draw-stage(stage) = {
    let points = eisenstein-positions(stage)
    let (xs, ys) = (points.map(point => point.at(0)), points.map(point => point.at(1)))
    let (x-min, y-min) = (calc.min(..xs), calc.min(..ys))
    let (width, height) = (calc.max(..xs) - x-min, calc.max(..ys) - y-min)
    let span = calc.max(width, height, 1.0)
    // Taper dots as stages get denser, but never below ~1pt wide on the page.
    let radius = calc.max(0.32 / calc.sqrt(points.len()), 0.5pt / (panel-size / span))
    // Include the dot radius in the fitted bounds so the outermost dots remain visible.
    let unit = panel-size / calc.max(width + 2 * radius, height + 2 * radius, 1.0)
    let dot = circle(radius: radius * unit, fill: blue.darken(5%))
    block(width: (width + 2 * radius) * unit, height: (height + 2 * radius) * unit, {
      for (x, y) in points { place(dx: (x - x-min) * unit, dy: (y-min + height - y) * unit, dot) }
    })
  }

  #stage-panels(panel-size, (2, 3, 4), draw-stage)
]

Simple repeated rules create intricate shapes. Within each row the iteration increases from left to right; each panel is resized to make its structure visible.
#v(14pt)
// The shallow Koch sequence gets its own strip; similarly shaped curves share a row.
#card-grid(
  columns: 1,
  (
    [1  Koch Curve],
    figure-1,
    [Replace each segment with four segments at one-third scale. The added triangular bump repeats at every level; turn angles are 60 degrees.],
  ),
)
#v(12pt)
#card-grid(
  columns: 3,
  (
    [2  Dragon Curve],
    figure-0,
    [A folding construction becomes repeated right-angle turns. The numbered panels show increasingly detailed iterations, each fitted to its own frame.],
  ),
  (
    [3  Gosper Curve],
    figure-2,
    [A seven-part replacement on a hexagonal grid builds a denser curve. The two drawing symbols have different replacement rules.],
  ),
  (
    [4  Sierpiński Arrowhead],
    figure-3,
    [A recursive path of 60-degree turns on a hexagonal grid. It never crosses itself, yet in the limit traces out the Sierpiński triangle.],
  ),
)
#v(12pt)
#card-grid(
  (
    [5  Sierpiński Carpet],
    figure-4,
    [Split a square into nine equal cells; remove the middle cell and repeat on the eight survivors. Black marks what remains.],
  ),
  (
    [6  Eisenstein],
    figure-5,
    [Copy the seed on a triangular lattice, rotate, and expand the arrangement. Here the marks are points rather than a continuous turtle path.],
  ),
)
#v(12pt)
#takeaway[*Same rule, finer detail.* $n$ is the iteration index, with the seed convention shown by each construction. Panel resizing hides changes in absolute size; compare structure rather than printed length.]
