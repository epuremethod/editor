// What a held pen opens: the first ring, the hexagon rings, the three
// color inputs (Ring, Fan, Compass) and the palettes. Everything here is
// pure: a pen's move in, the rings and the switch it flipped out. The
// numbers are the Pen page's.

type spot = Gesture.spot

let hold = 330
let dead = 16.
let enter = 36.
let cell = 18.
let hop = cell *. Math.sqrt(3.)
let strokeAt = hop *. 0.75
let ahead = 12.
let keep = 16.
let double = 36.
let widest = 192.

/** The widths the width cell steps through. Each octave from 0.0625 holds
 * four equal steps, so a step grows with the width: 0.125 from 0.5, 0.25 from
 * 1, 0.5 from 2, and on. */
let thinnest = 0.0625
let widths = Array.fromInitializer(~length=12, octave => thinnest *. Math.pow(2., ~exp=Int.toFloat(octave)))
  ->Array.flatMap(low => [low, low *. 1.25, low *. 1.5, low *. 1.75])
  ->Array.filter(width => width <= widest)

/** The width some steps away from the step nearest to a width. */
let stepWidth = (width: float, steps: int) => {
  let last = widths->Array.length - 1
  let nearest = widths->Array.reduceWithIndex(0, (best, one, index) =>
    Math.abs(one -. width) < Math.abs(widths->Array.getUnsafe(best) -. width) ? index : best
  )
  widths->Array.getUnsafe(Math.Int.max(0, Math.Int.min(last, nearest + steps)))
}
let leastOpacity = 0.1
/** The pixels that take the opacity from 1 to its least. */
let opacitySpan = 150.
/** Pixels of counted movement on an axis that change nothing. */
let widthDead = 12.
/** The time, in milliseconds, over which the width cell reads the movement. */
let axisWindow = 80.
/** An axis takes a movement only when it is this many times the other. */
let axisRatio = 1.5
let wedgeInner = 16.
let wedgeOuter = 46.
let lanes = 8
let wash = 0.45

let apexBack = 60.
let depth = 56.
let turns = 2.
let halfTurn = Math.Constants.pi /. turns
let ringSteps = 12
let peek = 0.3

let fullHue = 240.
let fullOther = 120.
let steps = 12
let fanBack = 60.
let safe = 36.
let window = 30.
let ease = 60.
let sharp = 1.25
let reverse = 2.4
let home = 18.
let hexCorner = 11.

let grey = 0.02
let tint = 0.15
let tintLight = 0.55
let darkest = 0.25
let lightest = 0.95

type searched = {sl: float, sc: float, sh: float}

let searched = [
  {sl: 0.223, sc: 0.1263, sh: 45.43},
  {sl: 0.1013, sc: 0.0874, sh: 31.92},
  {sl: 0.0607, sc: 0.0641, sh: 20.82},
  {sl: 0.0348, sc: 0.0485, sh: 6.8},
  {sl: 0.0191, sc: 0.0233, sh: 4.},
]

let clamp = (value, low, high) => Math.max(low, Math.min(high, value))
let add = (a: spot, b: spot): spot => {x: a.x +. b.x, y: a.y +. b.y}
let sub = (a: spot, b: spot): spot => {x: a.x -. b.x, y: a.y -. b.y}
let scale = (a: spot, k): spot => {x: a.x *. k, y: a.y *. k}
let dot = (a: spot, b: spot) => a.x *. b.x +. a.y *. b.y
let cross = (a: spot, b: spot) => a.x *. b.y -. a.y *. b.x
let dist = (a: spot, b: spot) => Math.hypot(a.x -. b.x, a.y -. b.y)
let magnitude = (a: spot) => Math.hypot(a.x, a.y)
let unit = (a: spot) => {
  let l = magnitude(a)
  scale(a, 1. /. (l == 0. ? 1. : l))
}
let right = (u: spot): spot => {x: -.u.y, y: u.x}
let turned = (u: spot, a): spot => {
  x: u.x *. Math.cos(a) -. u.y *. Math.sin(a),
  y: u.x *. Math.sin(a) +. u.y *. Math.cos(a),
}

/** Flat-top hexagons, with one center on the point. */
let snap = (x, y, r) => {
  let q = 2. /. 3. *. x /. r
  let k = (-.x /. 3. +. Math.sqrt(3.) /. 3. *. y) /. r
  let rq = ref(Math.round(q))
  let rk = ref(Math.round(k))
  let rs = Math.round(-.q -. k)
  let dq = Math.abs(rq.contents -. q)
  let dk = Math.abs(rk.contents -. k)
  let ds = Math.abs(rs +. q +. k)
  if dq > dk && dq > ds {
    rq := -.rk.contents -. rs
  } else if dk > ds {
    rk := -.rq.contents -. rs
  }
  (r *. 1.5 *. rq.contents, r *. Math.sqrt(3.) *. (rk.contents +. rq.contents /. 2.))
}

let hexOffset = (x, y) => {
  let (sx, sy) = snap(x, y, cell)
  Math.hypot(sx, sy)
}

// The rings.

type page =
  | Lanes
  | Tools
  | SettingsRing
  | ColorRing
  | CompassFirst
  | Families
  | PalettesOf(int)
  | ColorsOf(int, int)

type switchItem = Hand | ThemeSwitch | Form | Gaps

type toolItem = Undo | Redo | Paint | Pen | Eraser

type item =
  | Slot(int)
  | Hue(int)
  | Width
  | More
  | PaletteCell
  | ColorInput
  | Tool(toolItem)
  | Switch(switchItem)
  | Input(string)
  | Family(int)
  | Palette(int, int)
  | Choice(int, int, int)

let itemsOf = (page: page): array<option<item>> =>
  switch page {
  | Lanes => [Slot(3), Slot(4), Width, More, Slot(5), Slot(2), Slot(0), Slot(1)]->Array.map(item => Some(item))
  | Tools =>
    [Tool(Undo), Tool(Redo), More, Tool(Paint), Tool(Pen), Tool(Eraser)]->Array.map(item => Some(item))
  | SettingsRing =>
    [Some(Switch(Hand)), None, None, Some(Switch(ThemeSwitch)), Some(ColorInput), None]
  | ColorRing =>
    [Some(Switch(Form)), Some(Switch(Gaps)), None, Some(Input("compass")), Some(Input("rings")), Some(Input("turns"))]
  | CompassFirst =>
    [Hue(0), PaletteCell, Width, More, Hue(1), Hue(2), Hue(3), Hue(4)]->Array.map(item => Some(item))
  | Families => Array.fromInitializer(~length=6, index => Some(Family(index)))
  | PalettesOf(f) => Array.fromInitializer(~length=6, index => Some(Palette(f, index)))
  | ColorsOf(f, p) =>
    [Some(Choice(f, p, 0)), Some(Choice(f, p, 1)), None, Some(Choice(f, p, 2)), Some(Choice(f, p, 3)), Some(Choice(f, p, 4))]
  }

/** A ring of six cells is a flower of hexagons. The first rings have eight
 * wedges. */
let isFlower = (page: page) => itemsOf(page)->Array.length == 6

let isSwitch = (item: option<item>) =>
  switch item {
  | Some(Switch(_)) => true
  | _ => false
  }

let opensRing = (item: option<item>) =>
  switch item {
  | Some(More | ColorInput | PaletteCell | Family(_) | Palette(_)) => true
  | _ => false
  }

let nextPage = (item: option<item>, page: page) =>
  switch (item, page) {
  | (Some(ColorInput), _) => ColorRing
  | (Some(PaletteCell), _) => Families
  | (Some(Family(f)), _) => PalettesOf(f)
  | (Some(Palette(f, p)), _) => ColorsOf(f, p)
  | (_, CompassFirst) => Tools
  | (_, Lanes) => Tools
  | (_, Tools) => SettingsRing
  | (_, SettingsRing) => ColorRing
  | _ => page
  }

/** The lane of a place of the ring, mirrored for a left hand: a cell on the
 * strong side stays on the strong side. */
let itemOf = (page: page, lane: int, ~hand: string) => {
  let items = itemsOf(page)
  let count = items->Array.length
  items[hand == "left" ? mod(count - lane, count) : lane]->Option.flatMap(item => item)
}

let pi = Math.Constants.pi

let laneAngle = (lane: int) => -.pi /. 2. +. Int.toFloat(lane) *. 2. *. pi /. Int.toFloat(lanes)
let laneDir = (lane: int): spot => {x: Math.cos(laneAngle(lane)), y: Math.sin(laneAngle(lane))}
let laneOf = angle => {
  let turn = Math.Int.floor(Math.round((angle +. pi /. 2.) /. (2. *. pi) *. Int.toFloat(lanes)))
  mod(mod(turn, lanes) + lanes, lanes)
}

let compassDir = (i: int): spot => {
  x: Math.sin(Int.toFloat(i) *. pi /. 3.),
  y: -.Math.cos(Int.toFloat(i) *. pi /. 3.),
}
let compassSector = (v: spot) => {
  let sector = Math.Int.floor(Math.round(Math.atan2(~y=v.x, ~x=-.v.y) /. (pi /. 3.)))
  mod(mod(sector, 6) + 6, 6)
}

/** The direction of the hexagon under p from a center, or none in the
 * center's own hexagon. */
let compassCell = (node: spot, p: spot) => {
  let v = sub(p, node)
  let (sx, sy) = snap(v.x, v.y, cell)
  Math.hypot(sx, sy) < 1. ? None : Some(compassSector(v))
}

// Ring and Fan: one value of a color at a time.

type param = H | C | L

let nextParam = param =>
  switch param {
  | H => C
  | C => L
  | L => H
  }

let paramName = param =>
  switch param {
  | H => "hue"
  | C => "strength"
  | L => "lightness"
  }

let fullOf = param =>
  switch param {
  | H => fullHue
  | _ => fullOther
  }

let wave = (now, lo, hi, f) => {
  let span = hi -. lo
  if span <= 0. {
    lo
  } else {
    let u = clamp(now, lo, hi) -. lo +. f *. 2. *. span
    let cycle = 2. *. span
    let m = Float.mod(Float.mod(u, cycle) +. cycle, cycle)
    lo +. (m <= span ? m : cycle -. m)
  }
}

let around = (color: Color.t, param, f, stepped) => {
  let f = stepped > 0 ? Math.round(f *. Int.toFloat(stepped)) /. Int.toFloat(stepped) : f
  switch param {
  | H => {
      let h = Float.mod(Float.mod(color.h +. f *. 360., 360.) +. 360., 360.)
      color.c < grey && Math.abs(f) > 0.03
        ? {Color.h, c: tint, l: Math.max(color.l, tintLight)}
        : {...color, h}
    }
  | L => {...color, l: wave(color.l, darkest, lightest, f)}
  | C => {
      let high = Color.fit(color.l, 0.37, color.h)
      {...color, c: wave(Color.fit(color.l, color.c, color.h), 0., high, f)}
    }
  }
}

/** The f closest to the given one where the value fits. */
let nearestFit = (color, param, f, stepped) =>
  switch param {
  | C => f
  | _ => {
      let step = 1. /. (stepped > 0 ? Int.toFloat(stepped) : 720.)
      let from = stepped > 0 ? Math.round(f *. Int.toFloat(stepped)) /. Int.toFloat(stepped) : f
      let ok = x => Color.inRange(around(color, param, x, stepped))
      let found = ref(None)
      let index = ref(0.)
      while found.contents == None && index.contents *. step <= 1. {
        if ok(from +. index.contents *. step) {
          found := Some(from +. index.contents *. step)
        } else if ok(from -. index.contents *. step) {
          found := Some(from -. index.contents *. step)
        }
        index := index.contents +. 1.
      }
      found.contents->Option.getOr(0.)
    }
  }

let valueAt = (color, param, f, stepped, gaps) =>
  around(color, param, gaps ? nearestFit(color, param, f, stepped) : f, stepped)

type ring = {apex: spot, dir: spot, param: param, base: Color.t, reach: float}

type lengthened = {at: spot, len: float}

type fan = {
  node: spot,
  axis: spot,
  heading: spot,
  param: param,
  base: Color.t,
  sign: float,
  path: array<lengthened>,
  fanReach: float,
}

let ringCells = (form: string) => form == "hexagons" ? ringSteps : 0
let fanCells = (form: string) => form == "hexagons" ? steps : 0

type inRing = {forward: float, a: float, f: float}

let inRing = (ring: ring, p: spot) => {
  let v = sub(p, ring.apex)
  let r = magnitude(v)
  let a = Math.atan2(~y=cross(ring.dir, v), ~x=dot(ring.dir, v))
  {forward: r -. apexBack, a, f: a *. turns /. (2. *. pi)}
}

let insideRing = (ring: ring, p: spot) => {
  let at = inRing(ring, p)
  at.forward >= 0. && at.forward < depth -. 6. && Math.abs(at.a) <= ring.reach
}

let afterRing = (ring: ring, at: inRing, ~form, ~gaps) => {
  let dir = turned(ring.dir, at.a)
  let exit = add(ring.apex, scale(dir, apexBack +. depth))
  {
    apex: sub(exit, scale(dir, apexBack)),
    dir,
    param: nextParam(ring.param),
    base: valueAt(ring.base, ring.param, at.f, ringCells(form), gaps),
    reach: halfTurn,
  }
}

/** The value where the finger is in the rings: out of a ring keeps its
 * value and opens the next, and back through the inner edge goes to the
 * ring before. Answers the new stack and the value. */
let rec rings = (stack: array<ring>, p: spot, ~form, ~gaps): (array<ring>, Color.t) => {
  let last = stack->Array.length - 1
  let ring = stack->Array.getUnsafe(last)
  let at = inRing(ring, p)
  let reach = Math.max(ring.reach, Math.min(pi, Math.abs(at.a) +. halfTurn /. 2.))
  let ring = {...ring, reach}
  let stack = stack->Array.mapWithIndex((one, index) => index == last ? ring : one)
  if at.forward > depth {
    rings([...stack, afterRing(ring, at, ~form, ~gaps)], p, ~form, ~gaps)
  } else if last > 0 && at.forward < 0. && insideRing(stack->Array.getUnsafe(last - 1), p) {
    rings(stack->Array.slice(~start=0, ~end=last), p, ~form, ~gaps)
  } else {
    (stack, at.forward < 0. ? ring.base : valueAt(ring.base, ring.param, at.f, ringCells(form), gaps))
  }
}

let inFan = (fan: fan, p: spot, ~form) => {
  let v = sub(p, fan.node)
  let v = if form == "hexagons" {
    let x = dot(v, fan.axis)
    let y = dot(v, right(fan.axis))
    let (sx, sy) = snap(x, y, hexCorner)
    add(scale(fan.axis, sx), scale(right(fan.axis), sy))
  } else {
    v
  }
  let d = Math.max(0., magnitude(add(v, scale(fan.axis, fanBack))) -. fanBack -. safe)
  fan.sign *. d /. fullOf(fan.param)
}

let back = (path: array<lengthened>, length) => {
  let target = (path->Array.getUnsafe(path->Array.length - 1)).len -. length
  path->Array.toReversed->Array.find(one => one.len <= target)->Option.getOr(path->Array.getUnsafe(0))
}

let cornerOf = (path: array<lengthened>, a: lengthened, p: spot) => {
  let chord = sub(p, a.at)
  let n = magnitude(chord)
  let n = n == 0. ? 1. : n
  let (best, _) = path->Array.reduce((a, -1.), ((best, far), q) =>
    if q.len < a.len {
      (best, far)
    } else {
      let off = Math.abs(cross(chord, sub(q.at, a.at))) /. n
      off > far ? (q, off) : (best, far)
    }
  )
  best.at
}

/** The value where the finger is in the fans: a sharp turn keeps the value
 * and opens the next fan from the corner, and back to a fan's point closes
 * it. Answers the new stack and the value. */
let fans = (stack: array<fan>, p: spot, ~form, ~gaps): (array<fan>, Color.t) => {
  let last = stack->Array.length - 1
  let fan = stack->Array.getUnsafe(last)
  let behind = dist(p, sub(fan.node, scale(fan.axis, fanBack))) < fanBack -. 4.
  if last > 0 && (behind || dist(p, fan.node) < home) {
    let previous = stack->Array.getUnsafe(last - 1)
    let previous = {...previous, path: [{at: p, len: 0.}]}
    let stack = [...stack->Array.slice(~start=0, ~end=last - 1), previous]
    (stack, valueAt(previous.base, previous.param, inFan(previous, p, ~form), fanCells(form), gaps))
  } else {
    let end = fan.path->Array.getUnsafe(fan.path->Array.length - 1)
    let step = dist(end.at, p)
    let len = end.len +. step
    let fan = {
      ...fan,
      path: [...fan.path, {at: p, len}],
      fanReach: Math.max(fan.fanReach, dist(fan.node, p) +. 40.),
    }
    let recent = sub(p, (back(fan.path, window)).at)
    let n = magnitude(recent)
    let (fan, opened) =
      if len >= window && n > window /. 2. {
        let dir = scale(recent, 1. /. n)
        let angle = Math.atan2(~y=cross(fan.heading, dir), ~x=dot(fan.heading, dir))
        let size = Math.abs(angle)
        if size > sharp && size < reverse {
          let corner = cornerOf(fan.path, back(fan.path, 2. *. window), p)
          let out = dist(p, corner) > 1. ? unit(sub(p, corner)) : dir
          let fresh = {
            node: corner,
            axis: out,
            heading: out,
            param: nextParam(fan.param),
            base: valueAt(fan.base, fan.param, inFan(fan, corner, ~form), fanCells(form), gaps),
            sign: angle > 0. ? 1. : -1.,
            path: [{at: corner, len: 0.}, {at: p, len: dist(corner, p)}],
            fanReach: 0.,
          }
          (fan, Some(fresh))
        } else if size < sharp /. 2. {
          let k = Math.min(1., step /. ease)
          ({...fan, heading: unit(add(scale(fan.heading, 1. -. k), scale(dir, k)))}, None)
        } else {
          (fan, None)
        }
      } else {
        (fan, None)
      }
    let kept = stack->Array.slice(~start=0, ~end=last)
    switch opened {
    | Some(next) => (
        [...kept, fan, next],
        valueAt(next.base, next.param, inFan(next, p, ~form), fanCells(form), gaps),
      )
    | None => ([...kept, fan], valueAt(fan.base, fan.param, inFan(fan, p, ~form), fanCells(form), gaps))
    }
  }
}

// Compass: short strokes across glued hexagons.

type group = {at: spot, level: int, color: Color.t}

/** The color that direction i of a group gives: each direction moves one
 * value. Past the searched strokes, each stroke moves half as far. */
let compassNext = (group: group, i: int) => {
  let count = searched->Array.length
  let step = searched->Array.getUnsafe(Math.Int.min(group.level, count) - 1)
  let k = group.level > count ? Math.pow(2., ~exp=Int.toFloat(count - group.level)) : 1.
  let sign = i < 3 ? 1. : -1.
  let axis = mod(i, 3)
  let dl = axis == 0 ? sign *. step.sl : 0.
  let dc = axis == 1 ? sign *. step.sc : 0.
  let dh = axis == 2 ? sign *. step.sh : 0.
  let l = clamp(group.color.l +. dl *. k, 0.12, 0.98)
  let h = Float.mod(group.color.h +. dh *. k +. 360., 360.)
  ({l, c: Color.fit(l, clamp(group.color.c +. dc *. k, 0., 0.37), h), h}: Color.t)
}

let rec compass = (stack: array<group>, p: spot): (array<group>, Color.t) => {
  let top = stack->Array.getUnsafe(stack->Array.length - 1)
  if dist(p, top.at) > strokeAt {
    let pick = compassSector(sub(p, top.at))
    compass(
      [
        ...stack,
        {
          at: add(top.at, scale(compassDir(pick), hop)),
          level: top.level + 1,
          color: compassNext(top, pick),
        },
      ],
      p,
    )
  } else {
    (stack, compassCell(top.at, p)->Option.mapOr(top.color, cell => compassNext(top, cell)))
  }
}

// The whole gesture.

type stack = NoStack | RingStack(array<ring>) | FanStack(array<fan>) | CompassStack(array<group>)

type trace = {place: spot, at: float}

type entered =
  /** The width cell. `x` and `y` are the movement counted on each axis. */
  | InWidth({
      lane: int,
      at: spot,
      base: float,
      baseOpacity: float,
      last: spot,
      recent: array<trace>,
      x: float,
      y: float,
      /** The pen's path since it entered the width cell, in screen points. */
      trail: array<spot>,
    })
  | InLane({lane: int, at: spot})
  | InCompass({lane: int, at: spot})

/** What the rings read from the pad. */
type context = {
  hand: string,
  design: string,
  form: string,
  gaps: bool,
  width: float,
  opacity: float,
  /** The shown colors of the six lanes, and the alpha of each. */
  slots: array<Color.t>,
  alphas: array<float>,
  /** The chosen palette's five colors, for the theme. */
  colors: array<Color.t>,
  /** The chosen palette follows the theme: a Compass ring stops at it. */
  fixedPalette: bool,
}

type t = {
  /** Where the finger first held. */
  origin: spot,
  center: spot,
  /** Where the finger is. */
  finger: spot,
  page: page,
  /** The place of the ring under the finger. */
  lane: option<int>,
  /** The finger entered a cell during this contact. */
  acted: bool,
  contact: option<item>,
  entered: option<entered>,
  stack: stack,
  /** The color the lift gives, if the finger is in a selector. */
  value: option<Color.t>,
  /** The width and the opacity the lift gives, if the finger is on the width. */
  widthValue: option<float>,
  opacityValue: option<float>,
}

let opens = (center: spot, context: context) => {
  origin: center,
  center,
  finger: center,
  page: context.design == "compass" ? CompassFirst : Lanes,
  lane: None,
  acted: false,
  contact: None,
  entered: None,
  stack: NoStack,
  value: None,
  widthValue: None,
  opacityValue: None,
}

let firstStack = (center: spot, lane: int, at: option<spot>, context: context, slot: int) => {
  let dir = laneDir(lane)
  let base = Color.shown(context.slots->Array.getUnsafe(slot))
  if context.design == "rings" {
    RingStack([{apex: add(center, scale(dir, enter -. apexBack)), dir, param: H, base, reach: halfTurn}])
  } else {
    let node = add(center, scale(dir, enter))
    let path = switch at {
    | Some(at) => [{at: center, len: 0.}, {at, len: dist(center, at)}]
    | None => [{at: node, len: 0.}]
    }
    FanStack([
      {
        node,
        axis: dir,
        heading: switch at {
        | Some(at) => unit(sub(at, center))
        | None => dir
        },
        param: H,
        base,
        sign: 1.,
        path,
        fanReach: 0.,
      },
    ])
  }
}

/** The finger moved. Answers the rings and the switch it flipped, if any. */
let navigate = (menu: t, p: spot, context: context, ~t: float): (t, option<switchItem>) => {
  let menu = {...menu, finger: p}
  switch menu.entered {
  | None => {
      let v = sub(p, menu.center)
      let r = magnitude(v)
      let flower = isFlower(menu.page)
      let lane = flower
        ? compassCell(menu.center, p)
        : r < dead
        ? None
        : Some(laneOf(Math.atan2(~y=v.y, ~x=v.x)))
      let item = lane->Option.flatMap(lane => itemOf(menu.page, lane, ~hand=context.hand))
      let touched = lane != None && (!flower || hexOffset(v.x, v.y) < hop +. 1.)
      let contact = touched && (opensRing(item) || isSwitch(item)) ? item : None
      let fresh = contact != None && contact != menu.contact
      let menu = {...menu, lane, contact, acted: menu.acted || lane != None}
      if fresh && isSwitch(contact) {
        let flipped = switch contact {
        | Some(Switch(which)) => Some(which)
        | _ => None
        }
        (menu, flipped)
      } else if fresh {
        (
          {
            ...menu,
            center: add(p, scale(unit(v), ahead)),
            page: nextPage(item, menu.page),
            contact: None,
            stack: NoStack,
            lane: None,
          },
          None,
        )
      } else {
        switch (item, lane) {
        | (Some(Width), Some(lane)) if touched => (
            {
              ...menu,
              entered: Some(
                InWidth({
                  lane,
                  at: p,
                  base: context.width,
                  baseOpacity: context.opacity,
                  last: p,
                  recent: [{place: p, at: t}],
                  x: 0.,
                  y: 0.,
                  trail: [p],
                }),
              ),
              widthValue: Some(context.width),
              opacityValue: Some(context.opacity),
              stack: NoStack,
            },
            None,
          )
        | (Some(Hue(hue)), Some(lane)) =>
          if r > strokeAt && !context.fixedPalette {
            let color = context.colors->Array.getUnsafe(hue)
            let group = {at: add(menu.center, scale(laneDir(lane), hop)), level: 1, color}
            let (stack, value) = compass([group], p)
            (
              {
                ...menu,
                entered: Some(InCompass({lane, at: p})),
                stack: CompassStack(stack),
                value: Some(value),
              },
              None,
            )
          } else {
            ({...menu, stack: NoStack}, None)
          }
        | (Some(Slot(slot)), Some(lane)) =>
          if r >= enter {
            let stack = firstStack(menu.center, lane, Some(p), context, slot)
            ({...menu, entered: Some(InLane({lane, at: p})), stack, value: None}, None)
          } else {
            ({...menu, stack: firstStack(menu.center, lane, None, context, slot)}, None)
          }
        | _ => ({...menu, stack: NoStack}, None)
        }
      }
    }
  | Some(InWidth({lane, at, base, baseOpacity, last, recent, x, y, trail})) => {
      let dx = p.x -. last.x
      let dy = p.y -. last.y
      let kept = recent->Array.filter(one => t -. one.at <= axisWindow)
      let from = kept[0]->Option.mapOr(last, one => one.place)
      let wide = Math.abs(p.x -. from.x)
      let high = Math.abs(p.y -. from.y)
      let (x, y) = if high > 0. && high >= axisRatio *. wide {
        (x, y +. dy)
      } else if wide > 0. && wide >= axisRatio *. high {
        (x +. dx, y)
      } else {
        (x, y)
      }
      let beyond = d => (d < 0. ? -1. : 1.) *. Math.max(0., Math.abs(d) -. widthDead)
      let width = stepWidth(base, Float.toInt(-.beyond(y) /. (double /. 4.)))
      let opacity = clamp(baseOpacity +. beyond(x) *. (1. -. leastOpacity) /. opacitySpan, leastOpacity, 1.)
      (
        {
          ...menu,
          entered: Some(
            InWidth({
              lane,
              at,
              base,
              baseOpacity,
              last: p,
              recent: [...kept, {place: p, at: t}],
              x,
              y,
              trail: [...trail, p],
            }),
          ),
          widthValue: Some(width),
          opacityValue: Some(Math.round(opacity *. 100.) /. 100.),
        },
        None,
      )
    }
  | Some(InCompass(_)) =>
    switch menu.stack {
    | CompassStack(stack) => {
        let (stack, value) = compass(stack, p)
        ({...menu, stack: CompassStack(stack), value: Some(value)}, None)
      }
    | _ => (menu, None)
    }
  | Some(InLane({at})) =>
    switch menu.stack {
    | RingStack(stack) => {
        let (stack, value) = rings(stack, p, ~form=context.form, ~gaps=context.gaps)
        let value = stack->Array.length == 1 && dist(p, at) < keep ? None : Some(value)
        ({...menu, stack: RingStack(stack), value}, None)
      }
    | FanStack(stack) => {
        let (stack, value) = fans(stack, p, ~form=context.form, ~gaps=context.gaps)
        let value = stack->Array.length == 1 && dist(p, at) < keep ? None : Some(value)
        ({...menu, stack: FanStack(stack), value}, None)
      }
    | _ => (menu, None)
    }
  }
}

/** What the lift chooses. */
type outcome =
  | Nothing
  | ChoosesWidth(float, float)
  | ChoosesSlot(int, option<Color.t>)
  | ChoosesCompass(Color.t)
  | ChoosesPalette(int, int)
  | ChoosesCell(int, int, int)
  | ChoosesHue(int)
  | ChoosesInput(string)
  | ChoosesTool(toolItem)

let choose = (menu: t, context: context) =>
  switch menu.entered {
  | Some(InWidth(_)) =>
    switch (menu.widthValue, menu.opacityValue) {
    | (Some(width), Some(opacity)) => ChoosesWidth(width, opacity)
    | _ => Nothing
    }
  | Some(InCompass(_)) => menu.value->Option.mapOr(Nothing, color => ChoosesCompass(Color.shown(color)))
  | Some(InLane({lane})) =>
    switch itemOf(Lanes, lane, ~hand=context.hand) {
    | Some(Slot(slot)) => ChoosesSlot(slot, menu.value->Option.map(Color.shown))
    | _ => Nothing
    }
  | None =>
    switch menu.lane {
    | None =>
      switch menu.page {
      | ColorsOf(f, p) => ChoosesPalette(f, p)
      | _ => Nothing
      }
    | Some(lane) =>
      switch itemOf(menu.page, lane, ~hand=context.hand) {
      | None => Nothing
      | Some(Choice(f, p, place)) => ChoosesCell(f, p, place)
      | Some(Hue(hue)) => ChoosesHue(hue)
      | Some(Input(name)) => ChoosesInput(name)
      | Some(Slot(slot)) => ChoosesSlot(slot, None)
      | Some(Tool(tool)) => ChoosesTool(tool)
      | Some(_) => Nothing
      }
    }
  }
