#import "@preview/cetz:0.5.3": canvas, draw
#import draw: circle, content, line, rect

#set page(width: auto, height: auto, margin: 8pt, fill: none)
#set text(size: 15pt)

// 2D square-lattice Ising model, temperatures in units of J/k_B
#let t-c = 2 / calc.ln(1 + calc.sqrt(2)) // ≈ 2.269
#let onsager(T) = if T >= t-c { 0 } else { calc.pow(1 - calc.pow(calc.sinh(2 / T), -4), 1 / 8) }

// Wolff cluster Monte Carlo on an L×L periodic lattice with a MINSTD Lehmer RNG: flipping
// whole clusters equilibrates at T_c in ~150 flips where local Metropolis needs hundreds of sweeps
#let L = 40
#let rng-max = 2147483647
#let rng-mult = 48271 // RNG steps are inlined: function calls dominate the hot loop
#let wolff(T, flips, ordered: false, seed: 1) = {
  let rng-state = seed
  let n-sites = L * L
  let spins = ()
  for _ in range(n-sites) {
    if ordered {
      spins.push(1)
    } else {
      rng-state = calc.rem(rng-state * rng-mult, rng-max)
      spins.push(if rng-state < rng-max / 2 { 1 } else { -1 })
    }
  }
  let p-add = (1 - calc.exp(-2 / T)) * rng-max // bond probability between aligned neighbors
  let (left, right) = (
    range(L).map(x => calc.rem(x + L - 1, L)),
    range(L).map(x => calc.rem(x + 1, L)),
  )
  for _ in range(flips) {
    rng-state = calc.rem(rng-state * rng-mult, rng-max)
    let seed-site = calc.rem(rng-state, n-sites)
    let cluster-spin = spins.at(seed-site)
    spins.at(seed-site) = -cluster-spin
    let stack = (seed-site,)
    while stack.len() > 0 {
      let site = stack.pop()
      let x = calc.rem(site, L)
      let row = site - x
      for neighbor in (
        row + right.at(x),
        row + left.at(x),
        calc.rem(site + L, n-sites),
        calc.rem(site + n-sites - L, n-sites),
      ) {
        if spins.at(neighbor) == cluster-spin {
          rng-state = calc.rem(rng-state * rng-mult, rng-max)
          if rng-state < p-add {
            spins.at(neighbor) = -cluster-spin
            stack.push(neighbor)
          }
        }
      }
    }
  }
  spins
}

#let spin-up = rgb("#f08c00")
#let spin-down = rgb("#3b5bdb")
#let rgb8(col) = col.components(alpha: false).map(v => int(calc.round(v / 100% * 255)))
#let lattice-image(spins, size) = image(
  bytes(spins.map(spin => rgb8(if spin > 0 { spin-up } else { spin-down })).join()),
  format: (encoding: "rgb8", width: L, height: L),
  width: size,
  scaling: "pixelated",
)

#let snapshots = (
  (T: 1.5, spins: wolff(1.5, 10, ordered: true, seed: 7)),
  (T: t-c, spins: wolff(t-c, 160, seed: 25)),
  (T: 3.5, spins: wolff(3.5, 1000, seed: 13)),
)

#canvas({
  let (width, height) = (8, 4.6)
  let (t-max, m-max) = (4.5, 1.12)
  let px(T) = T / t-max * width
  let py(m) = m / m-max * height
  let axis-stroke = 1.2pt + black
  let snap-size = 2.45
  let snap-y = height + 0.9

  // Onsager magnetization: dense sampling near T_c where m ~ (T_c − T)^(1/8)
  let n-samples = 160
  let pts = ((0, py(1)),)
  for sample-idx in range(n-samples + 1) {
    let T = t-c * (1 - calc.pow(1 - sample-idx / n-samples, 6) * 0.85)
    pts.push((px(T), py(onsager(T))))
  }
  pts.push((px(t-c), 0))
  line(..pts, (0, 0), close: true, fill: rgb("#cdd3da"), stroke: none)
  line(..pts, stroke: (thickness: 3pt, join: "round"))
  line((px(t-c), 0), (px(t-max), 0), stroke: 3pt)

  // lattice snapshots linked to their temperatures on the curve
  let centers = (snap-size / 2, px(t-c), width - snap-size / 2)
  let captions = ([ordered\ ferromagnet], [critical\ point], [disordered\ paramagnet])
  for ((snap, cx), caption) in snapshots.zip(centers).zip(captions) {
    content((cx, snap-y + snap-size + 0.15), align(center, caption), anchor: "south")
    let marker = (px(snap.T), py(onsager(snap.T)))
    line(marker, (cx, snap-y), stroke: (paint: rgb("#7a8591"), thickness: 1pt, dash: "dashed"))
    content((cx, snap-y), lattice-image(snap.spins, snap-size * 1cm), anchor: "south")
    rect(
      (cx - snap-size / 2, snap-y),
      (cx + snap-size / 2, snap-y + snap-size),
      stroke: 1pt + black,
    )
    circle(marker, radius: 0.14, fill: rgb("#f2b134"), stroke: 1.5pt + black)
  }

  // axes
  line((0, height), (0, 0), (width, 0), stroke: axis-stroke)
  for T in (1, 3, 4) {
    line((px(T), 0), (px(T), 0.15), stroke: axis-stroke)
    content((px(T), -0.2), str(T), anchor: "north")
  }
  content((px(t-c), -0.2), $T_c$, anchor: "north")
  for m in (0, 1) {
    line((0, py(m)), (0.15, py(m)), stroke: axis-stroke)
    content((-0.15, py(m)), str(m), anchor: "east")
  }
  content((width / 2, -0.85), [temperature $k_B T slash J$], anchor: "north")
  content((-0.6, height / 2), angle: 90deg, [magnetization $m$], anchor: "south")

  // spin color legend below the temperature axis
  for (x, col, label) in ((1.6, spin-up, [spin up]), (4.6, spin-down, [spin down])) {
    rect((x, -2.05), (x + 0.35, -1.7), fill: col, stroke: 1pt + black)
    content((x + 0.5, -1.875), label, anchor: "west")
  }
})
