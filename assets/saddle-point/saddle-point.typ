#import "@preview/cetz:0.4.1": canvas, draw, drawable, matrix, util
#import "@preview/plotsy-3d:0.2.1": render-front-axis, render-rear-axis

#set page(width: auto, height: auto, margin: 8pt, fill: none)
#set text(size: 12pt)

// F(T, V) = V^2 - T^2 on a 32x32 grid over [-2, 2]^2: convex along V, concave along T, so the
// origin is a saddle. Drawn as native curves in one zero-size CeTZ content element, since 1024
// CeTZ `line`s (what plotsy-3d's `plot-3d-surface` emits) took 4x longer to compile.
#let surface(ctx) = {
  let ticks = range(-16, 17).map(idx => idx / 8)
  let grid = ticks.map(v => util
    .apply-transform(ctx.transform, ..ticks.map(t => (v, t, v * v - t * t)))
    // No y-flip: CeTZ 0.4.1 (pinned by plotsy-3d) already flips y in its default transform.
    .map(((x, y, _)) => (x * ctx.length, y * ctx.length)))
  let quad = curve.with(fill: rgb("#00008B").transparentize(50%), stroke: 0.02em)
  let quads = for (row, next-row) in grid.windows(2) {
    for (top, bottom) in row.windows(2).zip(next-row.windows(2)) {
      // Open strip like plotsy's 4-point `line`: the fill closes it, the stroke does not.
      let (start, ..rest) = top + bottom.rev()
      place(quad(curve.move(start), ..rest.map(curve.line)))
    }
  }
  // The surface lies inside the axes box, which sets the canvas bounds.
  (ctx: ctx, drawables: drawable.content((0, 0, 0), 0, 0, (), box(quads)))
}

// Same canvas as plotsy-3d's `plot-3d-surface`, with an explicit scale since its default
// (1, 1, 0.5) renders ~12x too large.
#context canvas({
  import draw: *
  let size = text.size.pt()
  set-transform(matrix.transform-rotate-dir((-2, 2, 4), (0, -1, 0)))
  scale(x: 0.1 * size, y: 0.06 * size, z: 0.03 * size)
  let bounds = (axis-low: (-2, -2, -4), axis-high: (2, 2, 4))
  render-rear-axis(..bounds, axis-step: (1, 1, 2), axis-text-size: 0.5em, axis-text-offset: 0.075)
  (surface,)
  render-front-axis(
    ..bounds,
    axis-label-size: 1em,
    front-axis-dot-scale: (0.5, 1),
    front-axis-thickness: 0.1em,
    axis-label-offset: (0.16, 0.12, 0.12),
    axis-labels: ($V$, $T$, $F(T,V)$),
  )
})
