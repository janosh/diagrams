#import "@preview/cetz:0.5.3": canvas, draw
#import draw: circle, content, line, rect

#set page(width: auto, height: auto, margin: 8pt, fill: none)
#set text(size: 16pt)

// One-loop SM running: α_i⁻¹(μ) = α_i⁻¹(M_Z) − b_i/(2π) ln(μ/M_Z)
// α⁻¹(M_Z) from PDG: α̂⁻¹(M_Z) = 127.95, ŝ²_Z = 0.2312, α_s(M_Z) = 0.1180
#let alpha-inv = (59.0, 29.6, 8.47) // U(1)_Y (GUT normalized), SU(2)_L, SU(3)_c
#let b-coeffs = (41 / 10, -19 / 6, -7) // one-loop beta function coefficients b_i
#let colors = (rgb("#1f6fb4"), rgb("#2a9d48"), rgb("#d0342c"))
#let log-mz = calc.log(91.19, base: 10)

#let (x-min, x-max) = (1.5, 19)
#let (y-min, y-max) = (0, 62)
#let (width, height) = (8, 7.6)
#let px(x) = (x - x-min) / (x-max - x-min) * width
#let py(y) = (y - y-min) / (y-max - y-min) * height
#let coupling(idx, log-mu) = (
  alpha-inv.at(idx) - b-coeffs.at(idx) / (2 * calc.pi) * (log-mu - log-mz) * calc.ln(10)
)

// pairwise crossings in log10(μ/GeV)
#let crossing(first, second) = {
  let delta(values) = values.at(first) - values.at(second)
  let log-mu = log-mz + delta(alpha-inv) * 2 * calc.pi / (delta(b-coeffs) * calc.ln(10))
  (log-mu, coupling(first, log-mu))
}
#let crossings = ((0, 1), (0, 2), (1, 2)).map(pair => crossing(..pair))

#canvas({
  let axis-stroke = 1.2pt + black
  let guide = (paint: rgb("#7a8591"), thickness: 1pt, dash: "dashed")

  // near-miss of unification: soft ellipse around the three pairwise crossings
  let (xs, ys) = (crossings.map(((x, _)) => px(x)), crossings.map(((_, y)) => py(y)))
  let (x-lo, x-hi, y-lo, y-hi) = (calc.min(..xs), calc.max(..xs), calc.min(..ys), calc.max(..ys))
  circle(
    ((x-lo + x-hi) / 2, (y-lo + y-hi) / 2),
    radius: ((x-hi - x-lo) / 2 + 0.45, (y-hi - y-lo) / 2 + 0.45),
    fill: rgb("#cdd3da"),
    stroke: guide,
  )

  // M_Z marker
  line((px(log-mz), 0), (px(log-mz), height), stroke: guide)
  content((px(log-mz), -0.12), $M_Z$, anchor: "north")

  // coupling lines
  for (idx, color) in colors.enumerate() {
    line(
      (px(log-mz), py(coupling(idx, log-mz))),
      (px(x-max), py(coupling(idx, x-max))),
      stroke: (paint: color, thickness: 3pt, cap: "round"),
    )
  }
  for (x, y) in crossings {
    circle((px(x), py(y)), radius: 0.09, fill: black, stroke: none)
  }

  // near-miss label above the shaded ellipse
  content(((x-lo + x-hi) / 2 - 0.4, y-hi + 0.6), [near unification], anchor: "south")

  // gauge group legend in the empty lower-right corner
  for (idx, name) in ([hypercharge $U(1)_Y$], [weak $S U(2)_L$], [strong $S U(3)_c$]).enumerate() {
    content(
      (width - 0.15, 0.15 + (2 - idx) * 0.62),
      text(fill: colors.at(idx))[$alpha_#(idx + 1)$: #name],
      anchor: "south-east",
    )
  }

  // line labels
  for (idx, label-x, anchor) in ((0, 6, "north-east"), (1, 6, "south"), (2, 5.5, "south-east")) {
    content(
      (px(label-x), py(coupling(idx, label-x))),
      text(fill: colors.at(idx), size: 20pt, $alpha_#(idx + 1)^(-1)$),
      anchor: anchor,
      padding: 0.2,
    )
  }

  // axes
  rect((0, 0), (width, height), stroke: axis-stroke)
  for x in (5, 10, 15) {
    line((px(x), 0), (px(x), 0.15), stroke: axis-stroke)
    content((px(x), -0.12), $10^#x$, anchor: "north")
  }
  for y in (0, 20, 40, 60) {
    line((0, py(y)), (0.15, py(y)), stroke: axis-stroke)
    content((-0.12, py(y)), str(y), anchor: "east")
  }
  content((width / 2, -0.85), [energy scale $mu$ (GeV)], anchor: "north")
  content((-1.0, height / 2), [inverse coupling $alpha^(-1)$], anchor: "south", angle: 90deg)
})
