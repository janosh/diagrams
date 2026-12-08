#set page(width: auto, height: auto, margin: 8pt, fill: none)

// Hanson's 2D cross-section of the quintic Calabi-Yau threefold: the complex curve
// z1^5 + z2^5 = 1 in C^2, built from 25 patches (k1, k2) via
// z1 = e^(2 pi i k1 / 5) cos(z)^(2/5), z2 = e^(2 pi i k2 / 5) sin(z)^(2/5), z = a + i b,
// projected to R^3 as (Re z1, Re z2, cos(alpha) Im z1 + sin(alpha) Im z2).
//
// Hidden surfaces are resolved rather than by a plain depth sort: triangles that
// pierce each other are cut along each other's planes, and the depth order of the pieces is
// corrected wherever pairwise occlusion tests (Newell's plane tests) contradict it.
// Native Typst polygons are used instead of CeTZ since CeTZ is ~100x slower per element.
#let n-pow = 5
#let b-max = 1.2
#let n-s = 15 // cells from each singular point (z = 0 or pi/2) to the middle line a = pi/4
#let n-t = 2 * n-s // cells along b in [-b-max, b-max] (matching n-s keeps mesh rings closed)
#let alpha = calc.pi / 4 // mixes Im z1 and Im z2 into the third real axis
#let yaw = 0.62 // view rotation about the vertical axis
#let pitch = 0.42 // view tilt toward the viewer
#let unit = 4.2cm // drawing scale
#let ring-step = 2 // draw every n-th mesh ring
#let on-ring(k) = calc.rem(k, ring-step) == 0
#let eps = 1e-9

// Complex numbers as (re, im) pairs.
#let c-cos((x, y)) = (calc.cos(x) * calc.cosh(y), -calc.sin(x) * calc.sinh(y))
#let c-sin((x, y)) = (calc.sin(x) * calc.cosh(y), calc.cos(x) * calc.sinh(y))
#let c-mul((a, b), (c, d)) = (a * c - b * d, a * d + b * c)
#let c-pow((x, y), p) = {
  // principal branch of w^p
  let r = calc.sqrt(x * x + y * y)
  if r == 0 { return (0.0, 0.0) }
  let phi = calc.atan2(x, y).rad() * p
  let rp = calc.pow(r, p)
  (rp * calc.cos(phi), rp * calc.sin(phi))
}

// Embed in R^3, then rotate into view coordinates (x right, y up, z toward the viewer).
#let to-view(z1, z2) = {
  let (x, y, z) = (z1.at(0), z2.at(0), calc.cos(alpha) * z1.at(1) + calc.sin(alpha) * z2.at(1))
  let (xr, zr) = (x * calc.cos(yaw) + z * calc.sin(yaw), -x * calc.sin(yaw) + z * calc.cos(yaw))
  (xr, y * calc.cos(pitch) - zr * calc.sin(pitch), y * calc.sin(pitch) + zr * calc.cos(pitch))
}

#let dot(p, q) = p.at(0) * q.at(0) + p.at(1) * q.at(1) + p.at(2) * q.at(2)
#let cross((ux, uy, uz), (vx, vy, vz)) = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
#let normalize(x, y, z) = {
  let len = calc.norm(x, y, z)
  if len == 0 { (0.0, 0.0, 1.0) } else { (x / len, y / len, z / len) }
}
#let lerp(p, q, t) = range(3).map(c => p.at(c) + (q.at(c) - p.at(c)) * t)
#let light = normalize(-0.45, 0.65, 0.62)
// Plane (nx, ny, nz, offset) of a triangle: n . p = offset, unit normal n facing the viewer (+z).
#let plane-of(((ax, ay, az), (bx, by, bz), (cx, cy, cz))) = {
  let (nx, ny, nz) = cross((bx - ax, by - ay, bz - az), (cx - ax, cy - ay, cz - az))
  let len = calc.norm(nx, ny, nz)
  if len == 0 { return (0.0, 0.0, 1.0, az) }
  if nz < 0 { len = -len }
  (nx / len, ny / len, nz / len, (nx * ax + ny * ay + nz * az) / len)
}
#let signed-dists(poly, (nx, ny, nz, offset)) = {
  let dists = ()
  for (x, y, z) in poly { dists.push(nx * x + ny * y + nz * z - offset) }
  dists
}
// Whether a polygon has vertices strictly on both sides of a plane, beyond eps.
#let straddles(d) = calc.min(..d) < -eps and calc.max(..d) > eps

// Split a convex polygon by a plane into its parts with at least 3 vertices. Polygons carry a
// mesh-line flag per edge (edge i runs from vertex i to i + 1); new cut edges are unflagged.
#let clip((poly, flags), pl) = {
  // Snap near-zero distances so vertices on the plane don't spawn zero-length edges.
  let d = signed-dists(poly, pl).map(v => if calc.abs(v) <= eps { 0.0 } else { v })
  if not straddles(d) { return ((poly, flags),) }
  let (front, back) = ((), ()) // (vertex, flag of the edge it starts)
  for (i, (p, dp, f)) in poly.zip(d, flags).enumerate() {
    let (q, dq) = (poly.at(calc.rem(i + 1, poly.len())), d.at(calc.rem(i + 1, poly.len())))
    if dp >= 0 { front.push((p, (dp > 0 or dq >= 0) and f)) }
    if dp <= 0 { back.push((p, (dp < 0 or dq <= 0) and f)) }
    if dp * dq < 0 {
      let x = lerp(p, q, dp / (dp - dq))
      front.push((x, dp < 0 and f)) // entering the front side continues edge p -> q
      back.push((x, dp > 0 and f))
    }
  }
  (front, back).filter(part => part.len() >= 3).map(part => array.zip(..part))
}

// Interval covered by a triangle straddling a plane on the line where it crosses that plane.
#let cut-interval(tri, d, dir) = {
  let vals = ()
  for i in range(3) {
    let (p, q, dp, dq) = (tri.at(i), tri.at(calc.rem(i + 1, 3)), d.at(i), d.at(calc.rem(i + 1, 3)))
    if dp == 0 { vals.push(dot(p, dir)) }
    if dp * dq < 0 { vals.push(dot(lerp(p, q, dp / (dp - dq)), dir)) }
  }
  (calc.min(..vals), calc.max(..vals))
}

// Edge lines (a, b, c, tol) of a convex polygon: a x + b y + c > tol strictly inside. Degenerate
// polygons get one line that separates everything, so they overlap nothing.
#let edge-lines(poly) = {
  let edges = poly.zip(poly.slice(1) + poly.slice(0, 1))
  let area = 0.0
  for ((ax, ay, _), (bx, by, _)) in edges { area += ax * by - bx * ay }
  if area == 0 { return ((0.0, 0.0, 0.0, 0.0),) }
  let lines = ()
  for ((ax, ay, _), (bx, by, _)) in edges {
    let (ex, ey) = if area > 0 { (bx - ax, by - ay) } else { (ax - bx, ay - by) }
    lines.push((-ey, ex, ey * ax - ex * ay, eps * (calc.abs(ex) + calc.abs(ey))))
  }
  lines
}
// Convex polygons p and q (with their edge lines) overlap in 2D, touching ones don't, unless an
// edge line of one has all vertices of the other outside or on it.
#let overlap-2d(p, lines-p, q, lines-q) = {
  for (lines, poly) in ((lines-p, q), (lines-q, p)) {
    for (a, b, c, tol) in lines {
      let inside = false
      for (x, y, _) in poly { inside = inside or a * x + b * y + c > tol }
      if not inside { return false }
    }
  }
  true
}

// Newell's plane tests on the signed distances dm of m to n's plane and dn of n to m's plane:
// a polygon behind the other's plane, or with the other in front of its own, goes first, else none.
#let newell-order(m, n, dm, dn, tol: 1e-7) = {
  let (m-lo, m-hi, n-lo, n-hi) = (calc.min(..dm), calc.max(..dm), calc.min(..dn), calc.max(..dn))
  if m-hi <= tol and m-lo < -tol or n-lo >= -tol and n-hi > tol { return (m, n) }
  if n-hi <= tol and n-lo < -tol or m-lo >= -tol and m-hi > tol { (n, m) }
}

#let bbox(pts) = {
  let (xs, ys, zs) = array.zip(..pts)
  (calc.min(..xs), calc.max(..xs), calc.min(..ys), calc.max(..ys), calc.min(..zs), calc.max(..zs))
}
// Pairs of overlapping bounding boxes, found on a uniform 3D grid.
#let close-pairs(boxes, cell: 0.1) = {
  let ranges = boxes.map(bb => bb.map(v => int(calc.floor(v / cell))))
  let lo = range(3).map(ax => calc.min(..ranges.map(r => r.at(2 * ax))))
  let size = range(3).map(ax => calc.max(..ranges.map(r => r.at(2 * ax + 1))) - lo.at(ax) + 1)
  let grid = range(size.product()).map(_ => ())
  for (n, (bb, (rx0, rx1, ry0, ry1, rz0, rz1))) in boxes.zip(ranges).enumerate() {
    for cx in range(rx0, rx1 + 1) {
      for cy in range(ry0, ry1 + 1) {
        for cz in range(rz0, rz1 + 1) {
          // sorts by x0; flags whether this is the box's first cell along each axis
          let idx = ((cx - lo.at(0)) * size.at(1) + cy - lo.at(1)) * size.at(2) + cz - lo.at(2)
          grid.at(idx).push((..bb, n, cx == rx0, cy == ry0, cz == rz0))
        }
      }
    }
  }
  let pairs = ()
  for members in grid {
    let k = members.len()
    if k < 2 { continue }
    // sweep along x: once a box starts right of the current one's end, so do all later ones
    let sorted = members.sorted()
    for i in range(k - 1) {
      let (x0, x1, y0, y1, z0, z1, m, fx, fy, fz) = sorted.at(i)
      for j in range(i + 1, k) {
        let (nx0, nx1, ny0, ny1, nz0, nz1, n, nfx, nfy, nfz) = sorted.at(j)
        if nx0 >= x1 { break }
        if y0 >= ny1 or ny0 >= y1 or z0 >= nz1 or nz0 >= z1 or x0 >= nx1 { continue }
        // report each pair only in the first cell both share
        if (fx or nfx) and (fy or nfy) and (fz or nfz) { pairs.push((m, n)) }
      }
    }
  }
  pairs
}

// (cos z^(2/5), sin z^(2/5)) on the parameter grid: each half of the strip a in [0, pi/2] is meshed
// outward from its singular point with a radial r^1.5 stretch, so cells stay evenly sized.
#let powers = (0, 1).map(half => range(n-s + 1).map(i => range(n-t + 1).map(j => {
  let (s, t) = (i / n-s, 2 * j / n-t - 1)
  let r = calc.pow(calc.max(s, calc.abs(t)), 1.5)
  let a = calc.pi / 4 * s * r
  let z = (if half == 0 { a } else { calc.pi / 2 - a }, b-max * t * r)
  (c-pow(c-cos(z), 2 / n-pow), c-pow(c-sin(z), 2 / n-pow))
})))

// Triangles of all 25 patches: (vertices, color, mesh-line flag per edge).
#let triangles = {
  let roots = range(n-pow).map(k => (calc.cos(k * 360deg / n-pow), calc.sin(k * 360deg / n-pow)))
  let out = ()
  for (k1, rot1) in roots.enumerate() {
    for (k2, rot2) in roots.enumerate() {
      let base = oklch((62 + 4 * k2) * 1%, 0.17, (k1 * 72 + k2 * 25) * 1deg)
      for half in powers {
        let pts = half.map(row => row.map(((w1, w2)) => to-view(c-mul(rot1, w1), c-mul(rot2, w2))))
        // Lambert shading from vertex normals: sums of the adjacent cell normals, with a zero
        // border so every vertex sums 4. Plain loops beat closures here.
        let zero = (0.0, 0.0, 0.0)
        let cell-normals = ((zero,) * (n-t + 2),)
        for i in range(n-s) {
          let row = (zero,)
          for j in range(n-t) {
            let ((ax, ay, az), (bx, by, bz)) = (pts.at(i).at(j), pts.at(i + 1).at(j + 1))
            let ((cx, cy, cz), (dx, dy, dz)) = (pts.at(i).at(j + 1), pts.at(i + 1).at(j))
            row.push(normalize(..cross((bx - ax, by - ay, bz - az), (cx - dx, cy - dy, cz - dz))))
          }
          cell-normals.push(row + (zero,))
        }
        cell-normals.push(cell-normals.first())
        let lit = ()
        for (above, below) in cell-normals.zip(cell-normals.slice(1)) {
          let row = ()
          for j in range(n-t + 1) {
            let ((ax, ay, az), (bx, by, bz)) = (above.at(j), above.at(j + 1))
            let ((cx, cy, cz), (dx, dy, dz)) = (below.at(j), below.at(j + 1))
            let normal = normalize(ax + bx + cx + dx, ay + by + cy + dy, az + bz + cz + dz)
            row.push(calc.abs(dot(normal, light)))
          }
          lit.push(row)
        }
        let shade(lit-sum) = base.darken((1 - (0.35 + 0.65 * lit-sum / 3)) * 100%)
        for i in range(n-s) {
          let (row0, row1, lit0, lit1) = (pts.at(i), pts.at(i + 1), lit.at(i), lit.at(i + 1))
          for j in range(n-t) {
            let (p00, p01, p10, p11) = (row0.at(j), row0.at(j + 1), row1.at(j), row1.at(j + 1))
            let (l00, l01, l10, l11) = (lit0.at(j), lit0.at(j + 1), lit1.at(j), lit1.at(j + 1))
            // Mesh lines are iso-a lines where |t| <= s and iso-b lines where s <= |t|; together
            // they form closed rings around the singular point. Flag every ring-step-th ring.
            let (t0, t1) = (calc.abs(j - n-s), calc.abs(j + 1 - n-s))
            let on-i = on-ring(i) and calc.max(t0, t1) <= i
            let on-i1 = on-ring(i + 1) and calc.max(t0, t1) <= i + 1
            let on-j = on-ring(t0) and i + 1 <= t0
            let on-j1 = on-ring(t1) and i + 1 <= t1
            out.push(((p00, p10, p11), shade(l00 + l10 + l11), (on-j, on-i1, false)))
            out.push(((p00, p11, p01), shade(l00 + l11 + l01), (false, on-j1, on-i)))
          }
        }
      }
    }
  }
  out
}

// Cut each triangle along the planes of the triangles it intersects, then collect Newell's
// painter-order constraints between pieces of triangles that overlap on screen.
#let (pieces, constraints) = {
  let tris = triangles.map(t => t.at(0))
  let planes = tris.map(plane-of)
  let lines = tris.map(edge-lines)
  let boxes = tris.map(bbox)
  let (cuts, overlapping) = (tris.map(_ => ()), ())
  // Broad phase on mesh quads (triangles 2q, 2q + 1; (q, q) pairs them), then their triangles.
  // Only pairs overlapping on screen can need a cut or constraint (test inlined for speed).
  let quad-boxes = tris.chunks(2).map(pair => bbox(pair.join()))
  for (q, r) in range(quad-boxes.len()).map(q => (q, q)) + close-pairs(quad-boxes) {
    for (m, n) in ((2 * q, 2 * r), (2 * q, 2 * r + 1), (2 * q + 1, 2 * r), (2 * q + 1, 2 * r + 1)) {
      if q == r and m >= n { continue }
      let ((x0, x1, y0, y1, z0, z1), (u0, u1, v0, v1, w0, w1)) = (boxes.at(m), boxes.at(n))
      if x0 >= u1 or u0 >= x1 or y0 >= v1 or v0 >= y1 or z0 >= w1 or w0 >= z1 { continue }
      let separated = false
      for (edges, tri) in ((lines.at(m), tris.at(n)), (lines.at(n), tris.at(m))) {
        let ((ax, ay, _), (bx, by, _), (cx, cy, _)) = tri
        for (a, b, c, tol) in edges {
          if calc.max(a * ax + b * ay, a * bx + b * by, a * cx + b * cy) + c <= tol {
            separated = true
            break
          }
        }
        if separated { break }
      }
      if separated { continue }
      let (tm, tn) = (tris.at(m), tris.at(n))
      let (dm, dn) = (signed-dists(tm, planes.at(n)), signed-dists(tn, planes.at(m)))
      overlapping.push((m, n, newell-order(m, n, dm, dn)))
      // like clip, ignore straddles within eps (e.g. vertices shared with the other triangle)
      if not straddles(dm) or not straddles(dn) { continue }
      let dir = cross(planes.at(m).slice(0, 3), planes.at(n).slice(0, 3))
      let ((m-lo, m-hi), (n-lo, n-hi)) = (cut-interval(tm, dm, dir), cut-interval(tn, dn, dir))
      if m-hi <= n-lo + eps or n-hi <= m-lo + eps { continue } // touching only
      cuts.at(m).push(planes.at(n))
      cuts.at(n).push(planes.at(m))
    }
  }
  let (pieces, ids) = ((), ())
  for (m, (tri, shade, flags)) in triangles.enumerate() {
    let parts = ((tri, flags),)
    for plane in cuts.at(m) { parts = parts.map(part => clip(part, plane)).join() }
    ids.push(range(pieces.len(), pieces.len() + parts.len()))
    for (part, part-flags) in parts {
      let part-lines = if parts.len() == 1 { lines.at(m) } else { edge-lines(part) }
      pieces.push((part, shade, part-flags, part-lines))
    }
  }
  let constraints = ()
  for (tri-m, tri-n, order) in overlapping {
    let (ids-m, ids-n) = (ids.at(tri-m), ids.at(tri-n))
    // uncut triangles were already tested in the cut loop
    let uncut = ids-m.len() == 1 and ids-n.len() == 1
    for m in ids-m {
      for n in ids-n {
        let ((poly-m, _, _, lines-m), (poly-n, _, _, lines-n)) = (pieces.at(m), pieces.at(n))
        if not uncut and not overlap-2d(poly-m, lines-m, poly-n, lines-n) { continue }
        // pieces lie within their triangles, so a triangle-level order holds for them too
        let pair = if order == none {
          let (plane-m, plane-n) = (planes.at(tri-m), planes.at(tri-n))
          newell-order(m, n, signed-dists(poly-m, plane-n), signed-dists(poly-n, plane-m))
        } else if order.first() == tri-m {
          (m, n)
        } else {
          (n, m)
        }
        if pair != none { constraints.push(pair) }
      }
    }
  }
  (pieces, constraints)
}

// Painter order: start from the mean depth and relax the sort keys until all constraints hold.
#let draw-order = {
  let key = pieces.map(((poly, ..)) => poly.map(p => p.at(2)).sum() / poly.len())
  // a cycle of constraints (cyclic overlap) would never settle, so fail instead of misdrawing
  let settled = false
  for _ in range(100) {
    if settled { break }
    settled = true
    for (first, second) in constraints {
      if key.at(first) >= key.at(second) {
        key.at(second) = key.at(first) + 1e-6
        settled = false
      }
    }
  }
  assert(settled, message: "painter order did not converge (cyclic overlap)")
  key.zip(range(key.len())).sorted().map(((_, i)) => i)
}

#{
  let (xs, ys, _) = array.zip(..pieces.map(p => p.at(0)).join())
  let (x0, x1, y0, y1) = (calc.min(..xs), calc.max(..xs), calc.min(..ys), calc.max(..ys))
  box(width: (x1 - x0) * unit, height: (y1 - y0) * unit, {
    for i in draw-order {
      let (poly, shade, flags, _) = pieces.at(i)
      let pts = poly.map(p => ((p.at(0) - x0) * unit, (y1 - p.at(1)) * unit))
      // a hairline in the fill color hides antialiasing seams between neighboring polygons
      place(polygon(fill: shade, stroke: (paint: shade, thickness: 0.3pt, join: "round"), ..pts))
      for k in range(pts.len()).filter(k => flags.at(k)) {
        let stroke = (paint: shade.darken(22%), thickness: 0.4pt, cap: "round")
        place(line(start: pts.at(k), end: pts.at(calc.rem(k + 1, pts.len())), stroke: stroke))
      }
    }
  })
}
