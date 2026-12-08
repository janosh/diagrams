#import "@preview/cetz:0.5.3"
#import cetz.draw: content, line, set-style
#import "@preview/epsilon:0.1.0": secant
#import "@preview/lilaq:0.4.0" as lq

#set text(size: 12pt)

#{
  let KAPPA = 1.4

  let deg(x) = x * 180 / calc.pi
  let rad(x) = x * calc.pi / 180

  /// Calculate the deflection angle for a given shock angle.
  let shock-polar(M, beta) = {
    calc.atan(
      2
        / calc.tan(beta)
        * (calc.pow(M, 2) * calc.pow(calc.sin(beta), 2) - 1)
        / (calc.pow(M, 2) * (KAPPA + calc.cos(2 * beta)) + 2),
    )
  }

  /// Calculate the normal mach number after a shock.
  let normal-mach-shock(M) = (
    calc.sqrt(
      (2 + (KAPPA - 1) * calc.pow(M, 2)) / (2 * KAPPA * calc.pow(M, 2) - (KAPPA - 1)),
    )
  )

  /// Calculate the mach number after the shock from the mach number before the shock.
  let shock-mach(mach_number, beta, theta) = (
    normal-mach-shock(mach_number * calc.sin(beta)) / calc.sin(beta - theta)
  )

  /// Shock angle that maximizes deflection for Mach $M$ (closed form).
  let max-shock-angle(M) = {
    let inv-m2 = 1 / (M * M) // stays finite for M = infinity
    let k1 = KAPPA + 1
    let root = calc.sqrt(k1 * (k1 / 16 + (KAPPA - 1) / 2 * inv-m2 + inv-m2 * inv-m2))
    calc.asin(calc.sqrt((k1 / 4 - inv-m2 + root) / KAPPA)).rad()
  }

  /// Densify samples near $theta = 0$ by subdividing the first interval 10-fold.
  let densify-near-zero(max-angle) = (
    lq
      .linspace(0, max-angle, num: 128)
      .enumerate()
      .map(((i, t)) => {
        if i == 1 { lq.linspace(0, t, num: 10) } else { (t,) }
      })
      .flatten()
  )

  /// Residual for finding the $hat(M) = 1$ locus at fixed upstream Mach.
  let mach-1-residual(M, shock-angle) = {
    shock-mach(M, shock-angle, shock-polar(M, shock-angle).rad()) - 1
  }

  /// Plot $(theta(beta), beta)$ from $(M, beta)$ sample pairs.
  let polar-curve-plot(data, ..plot-args) = lq.plot(
    data.map(((M, b)) => shock-polar(M, b).deg()),
    data.map(((_, b)) => deg(b)),
    color: black,
    mark: none,
    ..plot-args,
  )

  // Can't start at 0, because there's a division by tan(shock-angle) = 0.
  let shock-angles = lq.linspace(1e-9, 90, num: 256)
  // float.inf doesn't produce the correct result.
  let infinity = 1e100
  let mach-numbers = (
    (1.05, 1.1, 1.15, 1.2, 1.25, 1.3, 1.35, 1.4, 1.45, 1.5, 1.6, 1.7, 1.8, 1.9, 2, 2.1)
      + (2.2, 2.3, 2.4, 2.5, 2.6, 2.8, 3, 3.2, 3.4, 3.5, 3.6, 3.8, 4, 4.5, 5, 6, 8, 10)
      + (15, 20, infinity)
  )
  let highlighted-mach-numbers = (1.5, 2, 2.5, 3, 3.5, 4, 5, 10)

  let (width, height, xlim, ylim) = (24cm, 26cm, (0, 46), (0, 90))
  // The polars have ~9k points, where lilaq's per-point cost would dominate compile time, so
  // they're drawn as native curves on a box covering the data area.
  let ((x-min, x-max), (y-min, y-max)) = (xlim, ylim)
  let (x-span, y-span) = (x-max - x-min, y-max - y-min)
  let to-data-area((x, y)) = ((x - x-min) / x-span * width, (1 - (y - y-min) / y-span) * height)
  let polar-curves = for M in mach-numbers {
    let deflection-angles = shock-angles.map(b => shock-polar(M, rad(b)).deg())
    let max-deflection = calc.max(..deflection-angles)
    let tip = deflection-angles.position(t => t == max-deflection)
    let points = deflection-angles.zip(shock-angles).map(to-data-area)
    let thickness = if M in highlighted-mach-numbers { 1.2pt } else { 0.5pt }
    // weak solution up to the maximum deflection, dashed strong solution beyond it
    for (dash, branch) in (("solid", points.slice(0, tip + 1)), ("dashed", points.slice(tip))) {
      let components = (curve.move(branch.first()),) + branch.slice(1).map(curve.line)
      place(curve(stroke: (thickness: thickness, dash: dash), ..components))
    }
  }
  let shock-angle-plot = lq.place(
    xlim.at(0),
    ylim.at(1),
    align: top + left,
    clip: true,
    z-index: 2,
    box(width: width, height: height, polar-curves),
  )

  // Calculate maximum deflection angle for M = infinity
  let max-deflection-angle = shock-polar(infinity, max-shock-angle(infinity)).rad()

  let find-mach-for-deflection(deflection-angle) = {
    let M = secant(
      M => shock-polar(M, max-shock-angle(M)).rad() - deflection-angle,
      rad(60),
      rad(70),
    )
    if M == none { M = infinity }
    M
  }

  // Reuse the expensive Mach roots for both boundary curves.
  let boundary-machs = densify-near-zero(max-deflection-angle).map(find-mach-for-deflection)

  // Maximum-deflection line separating weak and strong solutions
  let solution-border-plot = polar-curve-plot(boundary-machs.map(M => (M, max-shock-angle(M))))

  let mach-1-data = boundary-machs.map(M => (
    M,
    secant(shock-angle => mach-1-residual(M, shock-angle), rad(60), rad(70), tolerance: 1e-6),
  ))
  let mach-1-plot = polar-curve-plot(mach-1-data, stroke: (dash: "dash-dotted"))

  let custom-label-placements = (
    "1.45": (coordinates: (9.95, 69.6), line: ((10.85, 69.55), 67.6)),
    "3.4": (coordinates: (34, 68), line: ((34.7, 67.9), 67)),
    "3.8": (coordinates: (38.8, 68.5), line: ((38.8, 68.5), 67.3)),
    "15": (coordinates: (45.2, 69.2), line: ((45.2, 69.2), 69)),
    "20": (coordinates: (45.1, 72.3), line: ((45.1, 72.3), 71.2)),
    str(infinity): (coordinates: (45.2, 63), line: ((45.5, 63.6), 64.1)),
  )

  // One label per Mach number, sitting at that curve's maximum-deflection tip unless
  // `custom-label-placements` moves it aside, in which case a leader line is added.
  let mach-label(M) = {
    let highlighted = M in highlighted-mach-numbers
    let custom = custom-label-placements.at(str(M), default: none)
    let ((x, y), pad-x, pad-y) = if custom == none {
      let tip = max-shock-angle(M)
      ((shock-polar(M, tip).deg(), deg(tip)), 0.07em, 0.3em)
    } else {
      (custom.coordinates, 0em, 0em)
    }

    let mach = if M == infinity { $#sym.infinity$ } else { [#M] }
    if highlighted { mach = strong(mach) }
    let body = pad(x: pad-x, y: pad-y, $#mach$)
    let labels = (
      lq.place(x, y, align: if highlighted { top + left } else { bottom + left }, body),
    )

    if custom != none {
      let ((leader-x, leader-y), target-angle) = custom.line
      labels.push(lq.plot(
        (leader-x, shock-polar(M, rad(target-angle)).deg()),
        (leader-y, target-angle),
        color: black,
        stroke: (thickness: 0.5pt),
        mark: none,
      ))
    }
    labels
  }

  // hat(M) = 1 label, pinned to where that locus crosses the M = 1.4 polar
  let mach-1-label = {
    let M = 1.4
    let shock-angle = deg(secant(angle => mach-1-residual(M, angle), rad(60), rad(70)))
    lq.place(
      shock-polar(M, rad(shock-angle)).deg(),
      shock-angle,
      align: top + right,
      pad(0.2em, $hat(M) = 1$),
    )
  }

  let label-plots = mach-numbers.map(mach-label).flatten() + (mach-1-label,)

  let geometry-drawing = cetz.canvas(
    length: 3cm,
    stroke: (thickness: 0.5pt, paint: black),
    padding: 0.2cm,
    {
      let theta = 15deg
      let beta = 65deg
      let M-length = 0.8
      let M-shock-length = 0.7

      set-style(
        mark: (fill: black, scale: 1.5),
        stroke: (thickness: 0.5pt),
        angle: (radius: 0.3, label-radius: .22),
        content: (padding: 2pt),
      )

      // angles
      for (angle, radius, greek, greek-radius) in (
        (beta, 0.45, $#sym.beta$, 80%),
        (theta, 0.54, $#sym.theta$, 120%),
      ) {
        cetz.angle.angle(
          (0, 0),
          (1, 0),
          (1, calc.tan(angle)),
          radius: radius,
          label: greek,
          label-radius: greek-radius,
          mark: (end: "stealth", scale: 0.5),
        )
      }

      let strong-stroke = (thickness: 1.2pt)

      line((-M-length, 0), (0, 0), mark: (end: "stealth"), stroke: strong-stroke, name: "mach")
      content("mach.mid", $M$, anchor: "south")
      line(
        (0, 0),
        (theta, M-shock-length),
        mark: (end: "stealth"),
        stroke: strong-stroke,
        name: "mach-shock",
      )
      content(
        ("mach-shock.start", 90%, "mach-shock.end"),
        $hat(M)$,
        angle: "mach-shock.end",
        padding: 0.07,
        anchor: "south",
      )
      line((0, 0), (M-length, 0), stroke: strong-stroke + (dash: (8pt, 4pt)))

      // shock
      let slope = calc.tan(beta)
      let (x1, x2) = (-0.2, 0.4)
      line((x1, x1 * slope), (x2, x2 * slope), name: "shock")

      let shift = (-0.01, 0.01) // offset of the second stroke that doubles the shock
      line((rel: shift, to: "shock.start"), (rel: shift, to: "shock.end"), name: "shock-line")

      content(
        ("shock-line.start", 65%, "shock-line.end"),
        [shock],
        angle: "shock-line.end",
        anchor: "south",
      )
    },
  )

  let drawing-plot = lq.place(80%, 88%, geometry-drawing)

  let legend-plots = (
    (color: black, label: "weak solution"),
    (color: black, stroke: (dash: "dashed"), label: "strong solution"),
    (color: black, stroke: (dash: "dash-dotted"), label: [sonic downstream flow $hat(M) = 1$]),
    (stroke: none, label: [curve labels: upstream Mach number $M$]),
    (stroke: none, label: [curve tips: maximum deflection]),
  ).map(args => lq.plot((), (), mark: none, ..args))

  let plots = (
    (shock-angle-plot, solution-border-plot, mach-1-plot, drawing-plot) + legend-plots + label-plots
  )

  set page(width: auto, height: auto, margin: 1cm, fill: none)
  set text(font: "New Computer Modern")
  set align(center)

  let axis = (tick-distance: 2, subticks: 1)
  let dof = calc.round(2 / (KAPPA - 1), digits: 3)

  lq.diagram(
    width: width,
    height: height,
    xlim: xlim,
    ylim: ylim,
    xaxis: axis,
    yaxis: axis,
    // the five-row legend sits in the empty region right of the curves, above the inset
    legend: (fill: rgb("#cdd3da"), position: right + horizon, dy: 21%),
    title: text(size: 16pt)[Diatomic gas ($f = dof$, $kappa = KAPPA$)],
    xlabel: [deflection angle $theta$ [°]],
    ylabel: [shock angle $beta$ [°]],
    ..plots,
  )
}
