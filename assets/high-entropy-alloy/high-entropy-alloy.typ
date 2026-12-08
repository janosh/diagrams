#import "@preview/cetz:0.5.3": canvas, draw, drawable, util

#set page(width: auto, height: auto, margin: 5pt, fill: none)
#set text(size: 12pt)

// All spheres are native circles in one CeTZ element, since per-element CeTZ overhead would
// dominate the compile time. `atoms` is an array of ((x, y), fill).
#let spheres(atoms, radius: 0.3) = {
  let (xs, ys) = array.zip(..atoms.map(atom => atom.first()))
  let (left, top) = (calc.min(..xs) - radius, calc.max(..ys) + radius)
  let (width, height) = (calc.max(..xs) + radius - left, top - calc.min(..ys) + radius)
  let disc = circle.with(radius: radius * 1cm, stroke: none)
  let body = box(width: width * 1cm, height: height * 1cm, {
    for ((x, y), fill) in atoms {
      let offset = (dx: (x - radius - left) * 1cm, dy: (top - y - radius) * 1cm)
      // The flat disc underneath is fully covered by the gradient, but drawing both
      // doubles up the antialiased rim so the sphere keeps a crisp edge.
      place(..offset, disc(fill: fill))
      place(..offset, disc(fill: gradient.radial(
        (fill.lighten(40%), 0%),
        (fill, 75%),
        (fill.darken(15%), 100%),
        // A broad, subdued highlight gives soft lighting without a white hotspot.
        focal-center: (30%, 25%),
      )))
    }
  })
  // Raw drawable, since `draw.content` would measure the body again. Only its center goes through
  // the canvas transform, so the spheres follow translations but are not scaled or rotated.
  let center = (left + width / 2, top - height / 2, 0.0)
  (
    ctx => {
      let pos = util.apply-transform(ctx.transform, center)
      (ctx: ctx, drawables: drawable.content(pos, width, height, (), body))
    },
  )
}

#canvas({
  let colors = (
    Al: rgb("#cc3333"),
    Co: rgb("#3333cc"),
    Cr: rgb("#006666"),
    Fe: rgb("#cc8000"),
    Ni: rgb("#aaaaee"),
  )
  // Deterministic position hash scatters the five elements across lattice sites.
  let hash-order = ("Al", "Cr", "Co", "Fe", "Ni")
  let site-color(col, layer, level) = colors.at(
    hash-order.at(calc.rem(col * 3 + layer * 5 + level * 7, 5)),
  )

  // Oblique projection: deeper layers shift down and to the right.
  let (x-factor, y-factor, z-spacing) = (0.3, -0.18, 1.1)
  spheres(for col in range(12) {
    for layer in range(4) {
      let (x, y) = (-col + x-factor * layer, y-factor * layer)
      // Corner sites, then body-center sites offset by half a cell.
      for level in range(4) { (((x, y + z-spacing * level), site-color(col, layer, level)),) }
      for level in range(3) {
        (((x + 0.5, y + z-spacing * level + 0.65), site-color(col, layer, level + 10)),)
      }
    }
  })

  for (idx, (element, color)) in colors.pairs().enumerate() {
    let pos = (2.5, 3 - idx * 0.8)
    // White on the light Fe and Ni spheres is only 3.2:1 and 2.2:1, so they get black labels.
    let label-fill = if element in ("Fe", "Ni") { black } else { white }
    spheres(((pos, color),))
    draw.content(pos, text(fill: label-fill, weight: "bold", element))
  }
})
