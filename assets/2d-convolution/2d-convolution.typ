#import "@preview/cetz:0.5.3": canvas, draw
#import draw: content, line

#set page(width: auto, height: auto, margin: 5pt, fill: none)
#set text(size: 12pt)

#canvas({
  // Each matrix is one native `grid` of unit cells (CeTZ's default 1cm), far cheaper than a CeTZ
  // `rect` + `content` per cell. Origins are top-left corners; corner(origin, row, col) is the
  // lattice point above-left of cell (row, col).
  let corner((x, y), row, col) = (x + col, y - row)
  let label-y = -7.55 // just below the 7-row input

  let draw-matrix(origin, values, label, fill: none) = {
    let n-cols = values.first().len()
    // Per-cell strokes (not grid lines) double-draw shared edges like separate rects would, and
    // glyph-bounds text edges center digits like CeTZ's `content`.
    let cells = values.flatten().map(value => box(width: 1cm, height: 1cm, stroke: .5pt, $#value$))
    content(origin, anchor: "north-west", text(top-edge: "bounds", bottom-edge: "bounds", grid(
      columns: n-cols,
      fill: fill,
      align: center + horizon,
      ..cells,
    )))
    content((origin.at(0) + n-cols / 2, label-y), label)
  }

  // highlight the input's top-right 3x3 patch
  draw-matrix(
    (0, 0),
    (
      (0, 1, 1, 1, 0, 0, 0),
      (0, 0, 1, 1, 1, 0, 0),
      (0, 0, 0, 1, 1, 1, 0),
      (0, 0, 0, 1, 1, 0, 0),
      (0, 0, 1, 1, 0, 0, 0),
      (0, 1, 1, 0, 0, 0, 0),
      (1, 1, 0, 0, 0, 0, 0),
    ),
    [input image $bold(I)$],
    fill: (col, row) => if row < 3 and col in (3, 4, 5) { rgb(255, 200, 150) },
  )
  content((7.5, -3.5), text(size: 18pt)[$*$])

  let kernel-origin = (8.5, -2)
  draw-matrix(
    kernel-origin,
    ((1, 0, 1), (0, 1, 0), (1, 0, 1)),
    [kernel (filter) $bold(K)$],
    fill: rgb("#9ae7e1"),
  )
  content((12, -3.5), text(size: 18pt)[$=$])

  let result-origin = (13, -1)
  // shade the output cell the kernel produces
  draw-matrix(
    result-origin,
    ((1, 4, 3, 4, 1), (1, 2, 4, 3, 3), (1, 2, 3, 4, 1), (1, 3, 3, 1, 1), (3, 3, 1, 1, 0)),
    [feature map $bold(I * K)$],
    fill: (col, row) => if (row, col) == (0, 3) { rgb(200, 200, 255) },
  )

  // dashed guides tie the input patch to the kernel, then the kernel to the cell it produces
  for (paint, from, to) in (
    (rgb(150, 220, 200), ((0, 0), 0, 6), (kernel-origin, 0, 0)),
    (rgb(150, 220, 200), ((0, 0), 3, 6), (kernel-origin, 3, 0)),
    (rgb(150, 150, 220), (kernel-origin, 0, 3), (result-origin, 0, 3)),
    (rgb(150, 150, 220), (kernel-origin, 3, 3), (result-origin, 1, 3)),
  ) {
    line(corner(..from), corner(..to), stroke: (dash: "dashed", paint: paint))
  }

  // Kernel weight multiplying each highlighted input cell.
  for row in range(3) {
    for col in (3, 4, 5) {
      content(
        corner((0, 0), row + 1, col),
        [×#calc.rem(row + col, 2)],
        anchor: "south-west",
        padding: 1pt,
      )
    }
  }
})
