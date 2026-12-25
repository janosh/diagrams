#import "@preview/cetz:0.5.3": canvas, draw
#import "@preview/cetz-plot:0.1.4": plot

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

// Stable coth form preserves the classical limit and avoids exp overflow.
#let energy-in-quanta(x) = {
  assert(x > 0, message: "beta hbar omega must be positive")
  1 / (2 * calc.tanh(x / 2))
}
#let energy-in-thermal-units(x) = {
  assert(x >= 0, message: "beta hbar omega must be nonnegative")
  if x == 0 { 1 } else { x * energy-in-quanta(x) }
}

// Both views use the same horizontal variable and plot geometry, but different energy units.
#let energy-plot(thermal-units: false) = {
  let (y-label, x-label, legend, zero-point, zero-point-label, mean-energy) = if thermal-units {
    (
      $chevron.l E chevron.r \/ (k_"B" T)$,
      $x = ℏ omega \/ (k_"B" T)$,
      "inner-north-west",
      x => x / 2,
      [zero-point contribution],
      energy-in-thermal-units,
    )
  } else {
    (
      $chevron.l E chevron.r \/ (ℏ omega)$,
      $x = beta ℏ omega$,
      "inner-north-east",
      x => 0.5,
      [zero-point floor],
      energy-in-quanta,
    )
  }
  let plot-size = (9, 6)
  canvas({
    draw.set-style(legend: (fill: rgb("#cdd3da")))
    plot.plot(
      size: plot-size,
      x-min: 0,
      x-max: 8,
      y-min: 0,
      y-max: 4.2,
      x-label: none,
      y-label: y-label,
      axis-style: "left",
      x-tick-step: 2,
      y-tick-step: 1,
      legend-style: (item: (spacing: .12), padding: .15, stroke: .4pt),
      legend: legend,
      {
        plot.add(
          style: (stroke: (paint: rgb("#a64a08"), thickness: 1pt, dash: "dashed")),
          domain: (0.1, 8),
          zero-point,
          label: zero-point-label,
        )
        plot.add(
          style: (stroke: rgb("#00706c") + 1.8pt),
          domain: (0.03, 8),
          samples: 240,
          mean-energy,
          label: [quantum mean energy],
        )
      },
    )
    draw.content((plot-size.at(0) / 2, -0.8), x-label)
  })
}

One energy formula connects thermal motion with zero-point motion. Compare the level spacing $ℏ omega$ with the thermal energy $k_"B" T$.
#v(14pt)
#card-grid(
  (
    [1  Increase frequency at fixed temperature],
    energy-plot(thermal-units: true),
    [At small level spacing, $chevron.l E chevron.r approx k_"B" T$: classical equipartition. At large spacing the zero-point term dominates. The energy rises monotonically.],
  ),
  (
    [2  Cool at fixed frequency],
    energy-plot(),
    [Move right by increasing $beta=1 \/ (k_"B" T)$. Thermal excitations freeze out; the mean energy approaches $ℏ omega \/ 2$, rather than zero.],
  ),
)
#v(12pt)
#takeaway[$chevron.l E chevron.r = ℏ omega (1/2 + 1/(e^(beta ℏ omega)-1))$. *The same horizontal variable, two energy units.* $omega$ is angular frequency; $ℏ$ is the reduced Planck constant.]
