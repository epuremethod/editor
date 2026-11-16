// The hexagons around the pen: the one form of every choice of the tray. A
// center hexagon sits under the pen, and up to six hexagons are glued around
// it, one in each direction: 0 at the top, then clockwise.

type spot = Gesture.spot

/** A center and its items, each with its direction. */
type t<'a> = {center: spot, items: array<('a, int)>}

type on<'a> = Center | Item('a)

/** The middle of the hexagon glued to a center in a direction. */
let placeOf = (center: spot, direction) =>
  Rings.add(center, Rings.scale(Rings.compassDir(direction), Rings.hop))

/** Each item and the middle of its hexagon. */
let places = (form: t<'a>) => form.items->Array.map(((item, direction)) => (item, placeOf(form.center, direction)))

/** The hexagon of the form that holds `p`, and its middle, or none. */
let at = (form: t<'a>, p: spot) => {
  let v = Rings.sub(p, form.center)
  let (x, y) = Rings.snap(v.x, v.y, Rings.cell)
  let out = Math.hypot(x, y)
  if out < 1. {
    Some((Center, form.center))
  } else if Math.abs(out -. Rings.hop) < 1. {
    let direction = Rings.compassSector({x, y})
    form.items
    ->Array.find(((_, one)) => one == direction)
    ->Option.map(((item, _)) => (Item(item), placeOf(form.center, direction)))
  } else {
    None
  }
}

/** The item under `p`, or none on the center or off the form. */
let itemAt = (form: t<'a>, p: spot) =>
  switch at(form, p) {
  | Some((Item(item), _)) => Some(item)
  | _ => None
  }
