#import "@preview/cetz:0.5.3": canvas, draw, vector
#import draw: arc, circle, content, group, line, merge-path, rect, scale, translate

// Smooth particle mesh Ewald, computed for six point charges in the z = 0 plane of a cubic cell with
// side 1. Meshes, spectra and force arrows are actual results, not sketches. The charges sit on a
// mesh plane in z, where the z splines are exact, so a 2D mesh with a kernel summed over k_z
// reproduces the 3D calculation.
// https://doi.org/10.1063/1.464397 https://doi.org/10.1063/1.470117
#set page(width: auto, height: auto, margin: 8pt, fill: none)
#let (ink, muted) = ("#19304E", "#5A6A80").map(rgb)
#let (short, short-fill, long, long-fill) = ("#06716E", "#DCEBE7", "#7750A3", "#E9E3F0").map(rgb)
#let color-of(q) = rgb(if q > 0 { "#C8402F" } else { "#2864BB" })
#set text(font: "Avenir Next", size: 14pt, fill: ink)
#set par(leading: 0.5em)

#let charges = (
  (0.14, 0.76, -1),
  (0.65, 0.80, 1),
  (0.81, 0.68, 1),
  (0.27, 0.34, -1),
  (0.41, 0.20, -1),
  (0.76, 0.27, 1),
)
#let focus = charges.at(2) // charge whose cutoff sphere and spline support are drawn
#let (K, split, r-cut) = (16, 6.4, 0.36) // mesh points per side, Ewald splitting beta, cutoff
#let nyquist = calc.quo(K, 2)
// Central difference: forces are slopes of the potentials below
#let slope(f, x, step: 1e-4) = (f(x + step) - f(x - step)) / (2 * step)

// === Short range: direct sum over minimum images within the cutoff ===
// erfc(x) from the Abramowitz-Stegun 7.1.26 rational fit, absolute error < 1.5e-7
#let erfc(x) = {
  let t = 1 / (1 + 0.3275911 * x)
  let cs = (1.061405429, -1.453152027, 1.421413741, -0.284496736, 0.254829592)
  cs.fold(0, (acc, c) => (acc + c) * t) * calc.exp(-x * x)
}
#let screened(r) = erfc(split * r) / r
// (dx, dy, distance, charge) of every image within the cutoff
#let neighbors((x, y, _)) = (
  charges
    .map(((x2, y2, q)) => {
      let (dx, dy) = (x2 - x, y2 - y).map(d => d - calc.round(d))
      (dx, dy, calc.norm(dx, dy), q)
    })
    .filter(((_, _, r, _)) => 0 < r and r < r-cut)
)
#let F-short = charges.map(charge => {
  let pair-force((dx, dy, r, q)) = (dx, dy).map(d => (
    charge.last() * q * slope(screened, r) * d / r
  ))
  neighbors(charge).map(pair-force).fold((0, 0), vector.add)
})

// === Long range: smooth PME with cubic B-splines on a [column x][row y] mesh ===
#let tabulate(f) = range(K).map(col => range(K).map(row => f(col, row)))
#let node(idx) = (idx + 0.5) / K
// Spline weight of a node for a charge at x, from their periodic distance in mesh spacings
#let weight(x, idx) = {
  let d = x - node(idx)
  let d = K * calc.abs(d - calc.round(d))
  if d < 1 { 2 / 3 - d * d + d * d * d / 2 } else { calc.pow(calc.max(2 - d, 0), 3) / 6 }
}
#let Q = tabulate((col, row) => charges
  .map(((x, y, q)) => q * weight(x, col) * weight(y, row))
  .sum())
// DFT of a mesh of (re, im) pairs: transform the rows and transpose, twice
#let dft(data, sign) = {
  for _ in range(2) {
    data = range(K).map(k => data.map(row => {
      let term((idx, (re, im))) = {
        let angle = sign * 2 * calc.pi * k * idx / K
        let (c, s) = (calc.cos(angle), calc.sin(angle))
        (re * c - im * s, re * s + im * c)
      }
      row.enumerate().map(term).fold((0, 0), vector.add)
    }))
  }
  data
}
// Ewald kernel 4 pi / k^2 e^(-k^2 / 4 beta^2) for k = 2 pi (m_x, m_y, m_z), without k = 0
#let kernel(..ms) = {
  let k2 = calc.pow(2 * calc.pi * calc.norm(..ms), 2)
  if k2 == 0 { 0 } else { 4 * calc.pi / k2 * calc.exp(-k2 / (4 * split * split)) }
}
#let Q-hat = dft(Q.map(col => col.map(q => (q, 0))), -1)
#let phi-hat = tabulate((col, row) => {
  let (mx, my) = (col, row).map(idx => calc.rem(idx + nyquist, K) - nyquist) // signed frequencies
  // dividing by |b(k)|^-2 undoes the smearing by the splines
  let smear = (mx, my).map(m => calc.pow((2 + calc.cos(2 * calc.pi * m / K)) / 3, 2)).product()
  let green = range(-nyquist, nyquist).map(mz => kernel(mx, my, mz)).sum() / smear
  Q-hat.at(col).at(row).map(part => part * green)
})
#let potential = dft(phi-hat, 1).map(col => col.map(array.first))
#let potential-at(x, y) = (
  tabulate((col, row) => weight(x, col) * weight(y, row) * potential.at(col).at(row))
    .flatten()
    .sum()
)
#let F-long = charges.map(((x, y, q)) => (
  -q * slope(x => potential-at(x, y), x),
  -q * slope(y => potential-at(x, y), y),
))

// === Drawing helpers ===
#let (side, pitch, pad) = (6.6, 8.6, 0.25) // panel side and spacing in cm, margin of images in cells
#let tip(color, scale) = (end: "stealth", fill: color, scale: scale)
#let dashed(color) = (paint: color, thickness: 1.4pt, dash: "dashed")
#let small = text.with(size: 12pt)
#let frame(size) = rect((0, 0), (size, size), stroke: muted + 0.9pt)

// Panel with lower-left corner at the local origin, drawn in cm
#let panel(col, y, color, title, body, caption) = group({
  translate((col * pitch, y))
  let title = text(15pt, weight: "bold", fill: color, title)
  content((side / 2, side + 0.4), title, anchor: "base")
  let caption = box(width: (side + 0.9) * 1cm, align(center, small(caption)))
  content((side / 2, -0.25), caption, anchor: "north")
  body
})
// Framed square behind a drawing in cell coordinates, showing `pad` cells of periodic images
#let cell(pad, body, backdrop: none) = {
  let clipped = box(width: side * 1cm, height: side * 1cm, clip: true, fill: white, backdrop)
  content((0, 0), clipped, anchor: "south-west")
  group({
    scale(side / (1 + 2 * pad))
    translate((pad, pad))
    body
  })
  frame(side)
}
// Native disc at cell coordinates for a `cell` backdrop
#let disc(pad, x, y, r, body: none, ..style) = {
  let unit = side * 1cm / (1 + 2 * pad)
  let disc = std.circle(radius: r, ..style, align(center + horizon, body))
  place(dx: (x + pad) * unit - r, dy: (1 + pad - y) * unit - r, disc)
}
#let images = for dx in (-1, 0, 1) {
  for dy in (-1, 0, 1) { charges.map(((x, y, q)) => (x + dx, y + dy, q)) }
}
#let ions(pad) = for (x, y, q) in images {
  let fill = color-of(q).lighten(if calc.min(x, y) > 0 and calc.max(x, y) < 1 { 0% } else { 55% })
  let sign = text(13pt, white, weight: "bold", if q > 0 { sym.plus } else { sym.minus })
  disc(pad, x, y, 0.2cm, fill: fill, stroke: white + 0.8pt, body: sign)
}
// Gaussian clouds e^(-beta^2 r^2) out to r = 2 / beta, with the charges' sign or the opposite one
#let clouds(sign) = for (x, y, q) in images {
  let stops = range(11).map(idx => {
    let alpha = 72% * (calc.exp(-idx * idx / 25) - calc.exp(-4))
    (color-of(sign * q).transparentize(100% - alpha), idx * 10%)
  })
  let radius = 2 / split * side * 1cm / (1 + 2 * pad)
  disc(pad, x, y, radius, fill: gradient.radial(..stops))
}
#let forces(vectors, color) = for ((x, y, _), (fx, fy)) in charges.zip(vectors) {
  let force = calc.norm(fx, fy)
  let len = 0.0072 * force
  if len < 0.02 { continue } // too short to draw
  let ends = (0.05, 0.05 + len).map(r => (x + r * fx / force, y + r * fy / force))
  // smaller heads on short arrows keep some shaft visible
  line(..ends, stroke: color + 2.2pt, mark: tip(color, calc.clamp(len * 7, 0.35, 0.65)))
}
// 4 x 4 nodes that share the focus charge
#let support = {
  let corner = focus.slice(0, 2).map(pos => (calc.ceil(pos * K - 0.5) - 2) / K)
  rect(corner, (rel: (4 / K, 4 / K)), stroke: long + 1.8pt, fill: long.transparentize(88%))
}
// One pixel per mesh node; shade maps a value to (color, saturation in [0, 1])
#let heatmap(width, vals, shade) = {
  let pixel(val) = {
    let (color, amount) = shade(val)
    let mixed = std.color.mix((white, 1 - amount), (color, amount), space: rgb)
    mixed.components(alpha: false).map(part => int(part / 100% * 255))
  }
  let pixels = array.zip(..vals).rev().flatten().map(pixel).flatten()
  let format = (encoding: "rgb8", width: K, height: K)
  image(bytes(pixels), format: format, width: width * 1cm, scaling: "pixelated")
}
#let peak = calc.max(..potential.flatten().map(calc.abs))
#let potential-map(saturation) = heatmap(side, potential, val => (
  color-of(val),
  saturation * calc.abs(val) / peak,
))

#canvas({
  // Cards: the long-range card flares open into the mesh pipeline below, like a zoom
  let (y-mesh, band-top, radius) = (-11.9, -2.8, 0.9)
  let card(col0, col1, y0, y1, fill) = rect(
    (col0 * pitch - 0.65, y0),
    (col1 * pitch + side + 0.65, y1),
    fill: fill,
    stroke: none,
    radius: 0.3,
  )
  card(1, 1, -1.8, side + 1.15, short-fill)
  card(2, 2, band-top - 0.5, side + 1.15, long-fill)
  card(0, 3, y-mesh - 2.2, band-top, long-fill)
  let (neck-l, neck-r) = (2 * pitch - 0.65, 2 * pitch + side + 0.65)
  merge-path(close: true, fill: long-fill, stroke: none, {
    arc((neck-l, band-top + radius), start: 0deg, stop: -90deg, radius: radius)
    // dip into the band to hide the anti-aliasing seam
    line((), (rel: (0, -0.2)), (neck-r + radius, band-top - 0.2), (rel: (0, 0.2)))
    arc((), start: 270deg, stop: 180deg, radius: radius)
  })

  // === Row 1: Ewald split ===
  let unit-cell = rect((0, 0), (1, 1), stroke: dashed(ink))
  panel(0, 0, ink, [Periodic point charges], cell(pad, backdrop: ions(pad), {
    unit-cell
    forces(F-short.zip(F-long).map(pair => vector.add(..pair)), ink)
  }))[Each charge feels every periodic image, but $sum q_i q_j slash r$ converges slowly and only conditionally. Arrows: forces.]
  panel(1, 0, short, [Short range: screened], cell(pad, backdrop: clouds(-1) + ions(pad), {
    unit-cell
    let (x, y, _) = focus
    for (dx, dy, ..) in neighbors(focus) {
      line(..(0.055, 0.945).map(t => (x + dx * t, y + dy * t)), stroke: muted + 1.2pt)
    }
    circle((x, y), radius: r-cut, stroke: dashed(short))
    forces(F-short, short)
  }))[An opposite Gaussian cloud screens each charge, so only the few pairs within $r_c$ count. Direct sum: $O(N)$.]
  panel(2, 0, long, [Long range: smooth], cell(
    pad,
    backdrop: clouds(1),
    unit-cell,
  ))[Add the clouds back. Their field reaches far but varies smoothly, so a coarse mesh resolves it.]
  for (col, sign) in ((1, $=$), (2, $+$)) {
    content((col * pitch - 1, side / 2), text(26pt, sign))
  }
  panel(3, 0, ink, [Splitting $1 slash r$], {
    let (r-max, v-max) = (0.52, 17)
    translate((0.3, 0.55))
    scale(x: (side - 0.5) / r-max, y: (side - 0.8) / v-max)
    let curve(f, r-min) = range(121).map(idx => {
      let r = r-min + (0.505 - r-min) * idx / 120
      (r, f(r))
    })
    let short-curve = curve(screened, 0.0415)
    let area = (..short-curve, (0.505, 0), (0, 0), (0, v-max))
    line(..area, stroke: none, fill: short.transparentize(82%))
    line(..curve(r => 1 / r, 0.059), stroke: rgb("#9AA6B5") + 4pt)
    line(..short-curve, stroke: short + 2.4pt)
    line(..curve(r => 1 / r - screened(r), 1e-3), stroke: long + 2.4pt)
    line((r-cut, 0), (r-cut, 4.6), stroke: dashed(short))
    for end in ((r-max, 0), (0, v-max)) {
      line((0, 0), end, stroke: muted + 1.1pt, mark: tip(muted, 0.7))
    }
    content((r-cut, 4.8), text(fill: short)[$r_c$], anchor: "south")
    content((r-max, 0), $r$, anchor: "north-east", padding: (top: 6pt))
    content((0.092, 13), text(fill: muted)[$1 slash r$], anchor: "west")
    content((0.165, 7.1), text(fill: long)[$"erf"(beta r) slash r$], anchor: "west")
    content((0.15, 1.95), text(fill: short)[$"erfc"(beta r) slash r$], anchor: "west")
  })[$beta$ sets the cloud width $1 slash beta$ and trades direct-sum work for mesh work.]

  // === Row 2: long-range part on the mesh ===
  let cost = [Particle mesh: with FFTs, the long-range part costs $O(N log N)$ instead of $O(N^(3 slash 2))$ for the plain Ewald sum]
  content(((3 * pitch + side) / 2, band-top - 0.75), text(fill: muted, cost))
  for (col, body) in ((1, [FFT]), (2, [FFT#super[−1]]), (3, none)) {
    let (x, y) = (col * pitch, y-mesh + side / 2)
    line((x - 1.75, y), (x - 0.25, y), stroke: long + 3pt, mark: tip(long, 1))
    content((x - 1, y + 0.3), small(fill: long, weight: "bold", body), anchor: "south")
  }

  panel(0, y-mesh, long, [1\. Spread charges], cell(0, {
    for pos in range(K).map(node) {
      line((pos, 0), (pos, 1), stroke: muted.lighten(55%) + 0.5pt)
      line((0, pos), (1, pos), stroke: muted.lighten(55%) + 0.5pt)
    }
    support
    // disc area is proportional to the node's charge
    for (col, column) in Q.enumerate() {
      for (row, q) in column.enumerate().filter(((_, q)) => calc.abs(q) > 5e-3) {
        let radius = 0.045 * calc.sqrt(calc.abs(q))
        circle(
          (node(col), node(row)),
          radius: radius,
          fill: color-of(q).lighten(25%),
          stroke: none,
        )
      }
    }
    for (x, y, q) in charges {
      circle((x, y), radius: 0.014, fill: white, stroke: color-of(q) + 1.8pt)
    }
  }))[Each charge (ring) is shared among its $4^3$ nearest nodes ($4 times 4$ in this slice) with B-spline weights.]
  panel(1, y-mesh, long, [2\. Solve Poisson in $bold(k)$-space], {
    // k = 0 in the middle; negative indices wrap to negative frequencies
    let spectra = (
      tabulate((col, row) => kernel(col - nyquist, row - nyquist)),
      tabulate((col, row) => calc.norm(..Q-hat.at(col - nyquist).at(row - nyquist))),
    )
    let labels = (
      [$hat(G)(bold(k))$\ #small[$= (4 pi) / k^2 e^(-k^2 slash 4 beta^2)$]],
      [$|hat(Q)(bold(k))|$\ #small(fill: muted)[mesh charge\ after FFT]],
    )
    let size = 3.05
    content((size / 2, side / 2), text(22pt, $times$))
    for (vals, label) in spectra.zip(labels) {
      // log color scale over four decades
      let peak = calc.max(..vals.flatten())
      let shade(val) = (long, calc.clamp(1 + calc.log(calc.max(val / peak, 1e-9)) / 4, 0, 1))
      content((0, 0), heatmap(size, vals, shade), anchor: "south-west")
      frame(size)
      content((size + 0.25, size / 2), label, anchor: "west")
      translate((0, side - size))
    }
  })[The convolution with $"erf"(beta r) slash r$ becomes one product per $bold(k)$. The Gaussian cuts off high $k$.]
  panel(2, y-mesh, long, [3\. Potential on the mesh], cell(
    0,
    backdrop: potential-map(0.85),
    none,
  ))[$phi.alt = "FFT"^(-1)[hat(G) hat(Q)]$ holds the long-range field of every charge and image.]
  panel(3, y-mesh, long, [4\. Interpolate forces], cell(
    0,
    backdrop: place(potential-map(0.38)) + ions(0),
    {
      support
      forces(F-long, long)
    },
  ))[Differentiating the same spline weights gives $bold(F)_i^"long" = -q_i nabla phi.alt(bold(r)_i)$. Adding $bold(F)_i^"short"$ gives the total force.]
})
