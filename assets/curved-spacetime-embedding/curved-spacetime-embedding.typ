#import "@preview/cetz:0.5.3": canvas, draw, drawable
#import draw: circle, content, line

#set page(width: auto, height: auto, margin: 8pt, fill: none)
#set text(size: 18pt)

// Flamm's paraboloid: the equatorial plane of the Schwarzschild metric embedded in flat 3D
// space has height z(r) = 2 sqrt(r_s (r - r_s)). All lengths are in units of r_s.
#let r-max = 5.0
#let height(r) = 2 * calc.sqrt(calc.max(r - 1, 0))
#let slope(r) = 1 / calc.sqrt(calc.max(r - 1, 1e-6)) // dz/dr
#let z-top = height(r-max)
#let r-of-z(z) = 1 + z * z / 4 // inverse of height(r)
#let r-orbit = 3.3 // outside the ISCO at 3 r_s, so a stable circular orbit
#let r-peri = 2.1 // periapsis of the light ray (photon sphere at 1.5 r_s)
#assert(r-peri > 1.5, message: "rays with periapsis inside the photon sphere are captured")

#let wire-color = rgb("#24507f")
#let ring-color = rgb("#0f8a7a")
#let ray-color = rgb("#d6336c")

// === perspective camera looking down into the well ===
#let elev = 52deg
#let cam-dist = 26.0
#let z-aim = z-top * 0.45
#let (ce, se) = (calc.cos(elev), calc.sin(elev))
#let cam = (0.0, -cam-dist * ce, z-aim + cam-dist * se)
#let view-depth((x, y, z)) = y * ce - (z - z-aim) * se
#let project((x, y, z)) = {
  let s = cam-dist / (cam-dist + view-depth((x, y, z)))
  (x * s, (y * se + (z - z-aim) * ce) * s)
}
#let surf(r, phi, lift: 0) = (r * calc.cos(phi), r * calc.sin(phi), height(r) + lift)
#let normal(r, phi) = {
  let (m, c, s) = (slope(r), calc.cos(phi), calc.sin(phi))
  let len = calc.sqrt(1 + m * m)
  (-m * c / len, -m * s / len, 1 / len)
}
#let dot(a, b) = a.zip(b).map(((p, q)) => p * q).sum()
#let sub(a, b) = a.zip(b).map(((p, q)) => p - q)

// The mass sits in the throat; it doubles as an occluder in the visibility test.
#let star-pos = (0.0, 0.0, 0.8)
#let star-rad = 1.08

// March from a point towards the camera; it is hidden if the ray pierces the surface
// (changes sides) or the star before rising above the rim. From above the surface the ray rises
// and skips the samples that provably stay clear of both (same result, far fewer samples).
#let visible(p, above: true) = {
  let (px, py, pz) = p
  let d = sub(cam, p)
  let (ux, uy, uz) = d.map(c => c / calc.norm(..d))
  let t = 0.06
  while true {
    let (qx, qy, qz) = (px + t * ux, py + t * uy, pz + t * uz)
    if qz > z-top + 0.01 { return true }
    let rq = calc.norm(qx, qy)
    if rq >= 1 and rq <= r-max {
      let gap = qz - 2 * calc.sqrt(rq - 1)
      if (above and gap < -0.005) or (not above and gap > 0.005) { return false }
    }
    let star-gap = calc.norm(rq, qz - star-pos.at(2)) - star-rad // the star is on the axis
    if star-gap < 0 { return false }
    // rq grows at most |u_xy| per unit of t and r-of-z(qz + 0.005) at least along its tangent
    // (valid for uz > 0, z >= 0), so the surface test can't fail before reach; the star test
    // can't fail within star-gap.
    let z-hide = qz + 0.005
    let surf-gap = (r-of-z(z-hide) - rq) / calc.max(1e-9, calc.norm(ux, uy) - z-hide * uz / 2)
    let reach = calc.min(surf-gap, star-gap) - 1e-6
    t += 0.07 * if above { calc.max(1, calc.floor(reach / 0.07)) } else { 1 }
  }
}
#let faces-camera(r, phi) = {
  let p = surf(r, phi)
  dot(normal(r, phi), sub(cam, p)) > 0
}

// Split a 3D polyline, given as (point, front-facing) pairs, into its visible projected runs.
#let visible-runs(samples) = {
  let (runs, run) = ((), ())
  for (p, above) in samples {
    if visible(p, above: above) {
      run.push(project(p))
    } else {
      if run.len() > 1 { runs.push(run) }
      run = ()
    }
  }
  if run.len() > 1 { runs.push(run) }
  runs
}
// a surface point lifted slightly off the surface, with whether its upper side faces the camera
#let sample(r, phi, lift: 0.01) = (surf(r, phi, lift: lift), faces-camera(r, phi))
#let ring(r, n, lift: 0.01) = range(n + 1).map(i => sample(r, i * 2 * calc.pi / n, lift: lift))
#let visible-lines(samples, stroke) = visible-runs(samples).map(run => (run, none, stroke))
// One CeTZ element holding native Typst curves, given as (.., points, fill, stroke) and painted in
// order. Far cheaper per shape than CeTZ elements.
#let native(shapes) = (
  ctx => {
    let (xs, ys) = array.zip(..shapes.map(((.., pts, _, _)) => pts).join())
    let (x-min, x-max) = (calc.min(..xs), calc.max(..xs))
    let (y-min, y-max) = (calc.min(..ys), calc.max(..ys))
    let (cx, cy) = ((x-min + x-max) / 2, (y-min + y-max) / 2)
    let body = box(for (.., pts, fill, stroke) in shapes {
      let (start, ..rest) = pts.map(((x, y)) => ((x - cx) * ctx.length, (cy - y) * ctx.length))
      place(curve(fill: fill, stroke: stroke, curve.move(start), ..rest.map(curve.line)))
    })
    (ctx: ctx, drawables: drawable.content((cx, cy, 0), x-max - x-min, y-max - y-min, (), body))
  },
)

// Light ray in the equatorial plane: u'' + u = (3/2) r_s u^2 with u = 1/r, RK4 in phi.
#let ray-points = {
  let b = r-peri / calc.sqrt(1 - 1 / r-peri)
  let accel(u) = -u + 1.5 * u * u
  let (u, w, phi, h) = (1 / 40, 0.0, 0.0, 0.01)
  w = calc.sqrt(1 / (b * b) - u * u + u * u * u)
  let pts = ()
  let phi-peri = none
  while u > 1 / 41 or phi-peri == none {
    let (k1u, k1w) = (w, accel(u))
    let (k2u, k2w) = (w + h / 2 * k1w, accel(u + h / 2 * k1u))
    let (k3u, k3w) = (w + h / 2 * k2w, accel(u + h / 2 * k2u))
    let (k4u, k4w) = (w + h * k3w, accel(u + h * k3u))
    let w-new = w + h / 6 * (k1w + 2 * k2w + 2 * k3w + k4w)
    u += h / 6 * (k1u + 2 * k2u + 2 * k3u + k4u)
    if phi-peri == none and w-new < 0 { phi-peri = phi }
    w = w-new
    phi += h
    if 1 / u <= r-max { pts.push((1 / u, phi)) }
  }
  // rotate the periapsis to phi = 0 (+x), so the ray swings around the right of the throat
  pts.map(((r, phi)) => (r, phi - phi-peri))
}

#canvas(length: 0.72cm, {
  let n-z = 15
  let n-phi = 60
  let light = (-0.45, -0.55, 0.7).map(c => c / calc.norm(-0.45, -0.55, 0.7))

  // shaded surface patches as (depth, points, fill, stroke), painted back to front around the star
  let star-c = project(star-pos)
  let patches = ()
  for k in range(n-z) {
    let (r0, r1) = (r-of-z(k * z-top / n-z), r-of-z((k + 1) * z-top / n-z))
    for ip in range(n-phi) {
      let (p0, p1) = (ip * 2 * calc.pi / n-phi, (ip + 1) * 2 * calc.pi / n-phi)
      let corners = ((r0, p0), (r1, p0), (r1, p1), (r0, p1)).map(((r, p)) => surf(r, p))
      let (rm, pm) = ((r0 + r1) / 2, (p0 + p1) / 2)
      let n = normal(rm, pm)
      let front = faces-camera(rm, pm)
      // the inner face is lit from the light; the outer face is in shadow
      let lit = if front { 0.35 + 0.65 * calc.max(0, dot(n, light)) } else { 0.15 }
      let fill = color.mix((rgb("#5f84b0"), 100% - lit * 100%), (rgb("#d3dce8"), lit * 100%))
      let pts = (corners + corners.slice(0, 1)).map(project)
      patches.push((corners.map(view-depth).sum() / 4, pts, fill, fill + 0.4pt))
    }
  }
  let patches = patches.sorted(key: it => -it.at(0))
  let split = patches.position(it => it.at(0) < view-depth(star-pos))
  native(patches.slice(0, split))
  circle(star-c, radius: star-rad * 0.95, stroke: rgb("#c2410c") + 0.8pt, fill: gradient.radial(
    // narrow lightness range so the star still reads as glowing once inverted
    rgb("#ffa94d"),
    rgb("#f76707"),
    rgb("#e8590c"),
    focal-center: (35%, 35%),
  ))
  native(patches.slice(split))

  // warm glow of the star on the surrounding surface, clear over the star itself
  circle(star-c, radius: 2.6, stroke: none, fill: gradient.radial(
    (rgb("#ff9f1c").transparentize(100%), 0%),
    (rgb("#ff9f1c").transparentize(100%), 30%),
    (rgb("#ff9f1c").transparentize(35%), 38%),
    (rgb("#ff9f1c").transparentize(100%), 100%),
  ))

  // wireframe: rings evenly spaced in height and radial lines every 15 deg
  let (wire, bold) = (wire-color + 0.85pt, wire-color + 1.4pt)
  native({
    for k in range(1, 9) {
      visible-lines(ring(r-of-z(k * z-top / 8), 180), if k == 8 { bold } else { wire })
    }
    for ip in range(24) {
      let phi = ip * 2 * calc.pi / 24
      visible-lines(range(0, 61).map(i => sample(r-of-z(i * z-top / 60), phi)), wire)
    }
    // throat circle r = r_s
    visible-lines(ring(1.0, 180).map(((p, _)) => (p, true)), bold)
    // planetary orbit
    let orbit = (paint: ring-color, thickness: 1.8pt, dash: "dashed")
    visible-lines(ring(r-orbit, 240, lift: 0.02), orbit)
  })

  // bent light ray, traveling from the near rim around the mass to the far rim
  let ray-runs = visible-runs(
    ray-points.map(((r, phi)) => sample(r, phi, lift: 0.03)),
  )
  for (idx, run) in ray-runs.enumerate() {
    let last = idx == ray-runs.len() - 1
    line(..run, stroke: ray-color + 2.2pt, mark: if last {
      (end: "stealth", fill: ray-color, scale: 1.4)
    })
  }

  // planet
  let planet-phi = -125deg / 1rad
  let planet = project(surf(r-orbit, planet-phi, lift: 0.25))
  circle(planet, radius: 0.45, stroke: rgb("#0b5d52") + 0.8pt, fill: gradient.radial(
    rgb("#38c9a0"),
    rgb("#0f8a7a"),
    focal-center: (35%, 35%),
  ))

  // embedding height below the funnel
  let bottom = project(surf(r-max, -90deg / 1rad)).at(1)
  content((0, bottom - 0.45), anchor: "north", align(center)[
    $z(r) = 2 sqrt(r_s (r - r_s))$ \
    $r_s$: Schwarzschild radius \
    #text(fill: ray-color)[light ray] · #text(fill: ring-color)[planet orbit]
  ])
})
