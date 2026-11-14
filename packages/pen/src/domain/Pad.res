open Tilia

// The pad: my strokes, the selection, the view, the rings and the settings.
// Pointer events go through the gestures, and their actions change the pad.
// The host gives the settings it saved as JSON and hears each change of them,
// and it gives the theme: the pad keeps no storage, and a reload starts a
// blank page.

/** A stroke keeps its pen points only so a host can read them (`raw`), and
 * so selection and the eraser have points to test: a stroke read from a file
 * has points along its curves. `line` is what the pen drew, fitted once: a
 * stroke with no line, as a host may give one, is fitted once when it is
 * first drawn. Only a paint area has `area`: its cuts. */
type stroke = {
  id: string,
  raw: array<Ink.point>,
  order?: int,
  ink?: Ink.ink,
  brush?: Brush.t,
  width?: float,
  line?: Ink.line,
  area?: array<Ink.cut>,
}

/** What one finger does after the tap zone. */
type hand = Lifted | Moving | Undecided | Circling | Scrolling

type size = {width: float, height: float}

type picked = Ink.picked

/** The frame of a picture of a rectangle of the pad: its corner in pad
 * units, the pixels for one pad unit, and its size in pixels. */
type shot = {x: float, y: float, k: float, w: int, h: int}

let shot = (~x, ~y, ~width, ~height, ~scale): option<shot> =>
  width > 0. && height > 0. && scale > 0.
    ? Some({
        x,
        y,
        k: scale,
        w: Math.ceil(width *. scale)->Float.toInt,
        h: Math.ceil(height *. scale)->Float.toInt,
      })
    : None

type t = {
  mutable strokes: array<stroke>,
  /** The stroke the pen draws now. Its `line` holds the frozen curves. */
  mutable live: option<stroke>,
  /** The raw point where the unfrozen tail of the live stroke starts. */
  mutable tail: int,
  /** The pen points of the live stroke: tilia does not track the points, so
   * a view that draws them watches this count. */
  mutable points: int,
  /** The ids of the selected strokes: one ink group. */
  mutable selection: array<string>,
  /** The box around the selected strokes, before a move. */
  selectionBox: option<Ink.bounds>,
  /** Where the loop that made the selection ended, in pad units. */
  mutable loopEnd: option<Ink.point>,
  /** The pane's size in CSS pixels, as the view gives it. */
  mutable pane: size,
  /** The middle of the delete cross on the screen, while a selection shows. */
  crossAt: option<Gesture.spot>,
  mutable view: Gesture.view,
  /** The rings a held pen opened, or none. */
  mutable menu: option<Rings.t>,
  mutable settings: Ink.settings,
  /** "light" or "dark", as the host gives it. */
  mutable theme: string,
  /** The shader effects the host asks for: none draws the ink alone. */
  mutable effect: array<Effect.pass>,
  /** What the host lays under the ink, if anything. Set it with `lays`. */
  mutable backdrop: option<Backdrop.t>,
  /** The ink glazes the page: it multiplies a light page and screens a dark
   * one, so a color over black print keeps the print black. */
  mutable glaze: bool,
  /** The colors the page gives, read by the view. */
  mutable tokens: Ink.tokens,
  /** There is something to undo, or to redo. */
  mutable undoable: bool,
  mutable redoable: bool,
  /** The eraser is touching, at this pad point. */
  mutable erasing: option<Ink.point>,
  mutable gesture: Gesture.state,
  /** A drag moves the selection, by this much so far, in pad units. */
  mutable hand: hand,
  mutable moved: Gesture.spot,
  /** A drag from empty paper: the finger's loop, in pad units. The strokes
   * it circles are selected. */
  mutable scrub: array<Ink.point>,
  /** Where the finger is now: the loop keeps a point only every few pixels. */
  mutable scrubTip: option<Ink.point>,
  /** The view glides on after a quick scroll, at this speed in pad units
   * per ms. */
  mutable glide: option<float>,
  /** What the last pen contact did, for a debug view. */
  mutable outcome: string,
  /** The host chooses the theme: the Theme switch shows only then. */
  themeSwitch: bool,
  /** The pad takes a pointer event. */
  takes: Gesture.event => unit,
  /** The glide runs for that many ms. */
  glides: float => unit,
  deletes: unit => unit,
  sets: Ink.settings => unit,
  /** The drawing a file held, or a blank page: it starts a new history. */
  loads: array<stroke> => unit,
  /** A blank page. */
  clears: unit => unit,
  /** Lays a backdrop under the ink, or takes it away. */
  lays: option<Backdrop.t> => unit,
  /** The mounted painter draws a shot and answers its PNG as base64. */
  mutable shoots: option<shot => option<string>>,
  /** A picture of a rectangle of the pad, given in pad units: the paper, the
   * backdrop and the ink as on screen, with no effect. `scale` is the pixels
   * for one pad unit. The answer is a PNG as base64 with no `data:` prefix,
   * or nothing when no painter is mounted, the rectangle is empty or the GPU
   * refuses the size. With no backdrop, the ink is on a transparent ground. */
  snapshot: (~x: float, ~y: float, ~width: float, ~height: float, ~scale: float) => promise<option<string>>,
}

/** Strokes this close, in pad units, are one ink group. lea reads it to
 * find the groups. */
let gap = 12.

/** The delete cross sits on a frame this far outside the selection's box,
 * and its middle stays this far inside the pane, in CSS pixels. */
let crossGap = 24.
let crossInset = 24.

/** Pen points along a cut of the eraser, and the piece it leaves that goes
 * away. */
let cutStep = 1.5
let crumb = 2.

/** A glide starts above this speed, and stops below `slowest`, in CSS
 * pixels per ms. */
let fastest = 0.2
let slowest = 0.02

/** A glide loses speed by a factor of e in this many ms, as iOS does. */
let friction = 325.

let origin: Gesture.view = {x: 0., y: 0., zoom: 1.}

/** The defaults, with what was saved over them: an older pad may lack a
 * setting. */
let merged: (Ink.settings, Ink.settings) => Ink.settings = %raw(`(defaults, saved) => ({...defaults, ...saved})`)

external json: 'a => JSON.t = "%identity"
external cast: JSON.t => 'a = "%identity"

/** A saved Compass choice, of any shape: a wrong color reads as none, and
 * so does a cell outside the palettes. */
let readPicked = (value: JSON.t): option<picked> =>
  switch value {
  | Object(fields) =>
    let cell = switch fields->Dict.get("cell") {
    | Some(Array([Number(f), Number(p), Number(place)])) =>
      let (f, p, place) = (f->Float.toInt, p->Float.toInt, place->Float.toInt)
      Palette.families[f]
      ->Option.flatMap(family => family.palettes[p])
      ->Option.flatMap(palette => palette.colors[place])
      ->Option.map(_ => (f, p, place))
    | _ => None
    }
    switch (fields->Dict.get("color"), fields->Dict.get("wash")) {
    | (Some(Object(color)), wash) =>
      switch (color->Dict.get("l"), color->Dict.get("c"), color->Dict.get("h")) {
      | (Some(Number(l)), Some(Number(c)), Some(Number(h))) =>
        Some({color: {l, c, h}, cell, wash: wash == Some(Boolean(true))})
      | _ => None
      }
    | _ => None
    }
  | _ => None
  }

/** The settings a host saved, as JSON: a missing or wrong setting reads as
 * its default, and so does a wrong free color. */
let read = (saved: JSON.t): Ink.settings =>
  switch saved {
  | Object(_) =>
    let settings = merged(Ink.defaults, saved->cast)
    {
      ...settings,
      colors: Ink.readColors(json(settings.colors)),
      tips: Ink.readTips(json(settings.tips)),
      eraser: Ink.readEraser(json(settings.eraser)),
      lane: Ink.readLane(json(settings.lane)),
      tool: Ink.readTool(json(settings.tool)),
      picked: readPicked(json(settings.picked)),
    }
  | _ => Ink.defaults
  }

let spotOf = (point: Ink.point): Gesture.spot => {x: point.x, y: point.y}

let brushOf = (stroke: stroke) => stroke.brush->Option.getOr(Brush.pen)

let widthOf = (stroke: stroke, settings: Ink.settings) => stroke.width->Option.getOr(settings.width)

/** A stroke's line: what was fitted when it was drawn, or a first fit of its
 * pen points. */
let lineOf = (stroke: stroke, settings: Ink.settings) =>
  switch stroke.line {
  | Some(line) => line
  | None => Brush.line(brushOf(stroke), stroke.raw, settings)
  }

let isArea = (stroke: stroke) => stroke.area != None

@val external freeze: 'a => 'a = "Object.freeze"

/** A stroke is only ever replaced whole. The pad keeps its strokes in a
 * frozen array, so tilia tracks the array and gives the strokes back as they
 * are, with no proxy over their points. */
let stores = (pad: t, strokes: array<stroke>) => pad.strokes = freeze(strokes->Array.copy)

/** The live stroke is frozen for the same reason: the pen pushes its points
 * and its curves grow, and `points` tells of each new point. */
let living = (stroke: stroke) => freeze(stroke)

/** The point is inside the loop (ray casting): the loop closes from its
 * last point back to its first. */
let inside = (loop: array<Ink.point>, point: Ink.point) => {
  let count = loop->Array.length
  let within = ref(false)
  for index in 0 to count - 1 {
    let a = loop->Array.getUnsafe(index)
    let b = loop->Array.getUnsafe(index == 0 ? count - 1 : index - 1)
    if (
      a.y > point.y != (b.y > point.y) &&
        point.x < (b.x -. a.x) *. (point.y -. a.y) /. (b.y -. a.y) +. a.x
    ) {
      within := !within.contents
    }
  }
  within.contents
}

/** At most this many points of a stroke are tested against a loop. */
let tested = 16

/** A stroke is circled when at least half of its points are inside the
 * loop: its box must touch the loop's box, and a sample of its points is
 * tested, so a long stroke costs no more than a short one. */
let circled = (loop: array<Ink.point>, raw: array<Ink.point>, ~box=Ink.bounds(loop)) =>
  loop->Array.length >= 3 &&
  raw->Array.length > 0 &&
  Ink.near(box, Ink.bounds(raw), 0.) && {
      let count = raw->Array.length
      let sample =
        count <= tested
          ? raw
          : Array.fromInitializer(~length=tested, index => raw->Array.getUnsafe(index * (count - 1) / (tested - 1)))
      Int.toFloat(sample->Array.filter(point => inside(loop, point))->Array.length) >=
        Int.toFloat(sample->Array.length) /. 2.
    }

/** The box around the selected strokes, before a move. */
let selectionBoxOf = (pad: t) => {
  let selected = Set.fromArray(pad.selection)
  switch pad.strokes->Array.filter(stroke => selected->Set.has(stroke.id)) {
  | [] => None
  | selected => Some(selected->Array.flatMap(stroke => stroke.raw)->Ink.bounds)
  }
}

/** On a frame around the selection's box, at its point nearest to the
 * loop's end, and inside the pane. A loop's end inside the frame goes out by
 * the nearest side. A selection with no loop end takes the top right corner. */
let crossOf = (pad: t) =>
  switch pad.selectionBox {
  | Some(box) => {
      let {view, moved, pane} = pad
      let screenX = x => (x +. moved.x -. view.x) *. view.zoom
      let screenY = y => (y +. moved.y -. view.y) *. view.zoom
      let left = screenX(box.left) -. crossGap
      let right = screenX(box.right) +. crossGap
      let top = screenY(box.top) -. crossGap
      let bottom = screenY(box.bottom) +. crossGap
      let end = pad.loopEnd->Option.getOr({x: box.right, y: box.top, p: 1.})
      let (ex, ey) = (screenX(end.x), screenY(end.y))
      let within = (value, low, high) => Math.max(low, Math.min(value, high))
      let (x, y) = if ex > left && ex < right && ey > top && ey < bottom {
        let sides = [
          (ex -. left, (left, ey)),
          (right -. ex, (right, ey)),
          (ey -. top, (ex, top)),
          (bottom -. ey, (ex, bottom)),
        ]
        let (_, point) = sides->Array.reduce(sides->Array.getUnsafe(0), (best, side) => {
          let (distance, _) = side
          let (nearest, _) = best
          distance < nearest ? side : best
        })
        point
      } else {
        (within(ex, left, right), within(ey, top, bottom))
      }
      Some({
        Gesture.x: within(x, crossInset, pane.width -. crossInset),
        y: within(y, crossInset, pane.height -. crossInset),
      })
    }
  | _ => None
  }

/** The strokes the loop circles, in their order. */
let circles = (pad: t) => {
  // A plain copy: through tilia's proxy, each read of a point is slow, and
  // the test reads the loop once for each sampled point of each stroke.
  let loop = pad.scrub->Array.map((point): Ink.point => {x: point.x, y: point.y, p: point.p})
  let box = Ink.bounds(loop)
  pad.strokes
  ->Array.filter(stroke => circled(loop, stroke.raw, ~box))
  ->Array.map(stroke => stroke.id)
}

/** The loop keeps a point only this far from the last one, in CSS pixels. */
let step = 4.

// The eraser.

/** The two segments come closer than `reach`, by their boxes. */
let segmentsNear = (p0: Ink.point, p1: Ink.point, a: Ink.point, b: Ink.point, reach) =>
  Math.max(Math.min(p0.x, p1.x) -. Math.max(a.x, b.x), Math.min(a.x, b.x) -. Math.max(p0.x, p1.x)) < reach &&
  Math.max(Math.min(p0.y, p1.y) -. Math.max(a.y, b.y), Math.min(a.y, b.y) -. Math.max(p0.y, p1.y)) < reach

let lengthOf = (points: array<Ink.point>) =>
  points->Array.reduceWithIndex(0., (sum, point, index) =>
    index == 0 ? sum : sum +. Ink.distance(points->Array.getUnsafe(index - 1), point)
  )

/** The eraser, from a to b at this width: a paint area remembers the cut, a
 * line keeps the pieces outside the band, each with its own curves. */
let cuts = (stroke: stroke, a: Ink.point, b: Ink.point, width: float, settings: Ink.settings, ~pieceId) =>
  switch stroke.area {
  | Some(area) =>
    let reach = width /. 2.
    if (
      inside(stroke.raw, a) || inside(stroke.raw, b) ||
      stroke.raw->Array.some(point => Ink.toSegment(point, a, b) < reach)
    ) {
      [{...stroke, area: [...area, {a, b, width}]}]
    } else {
      [stroke]
    }
  | None => {
      let reach = (width +. widthOf(stroke, settings)) /. 2.
      let near =
        stroke.raw->Array.someWithIndex((q, index) =>
          index > 0 && segmentsNear(stroke.raw->Array.getUnsafe(index - 1), q, a, b, reach)
        )
      if !near {
        [stroke]
      } else {
        let pieces = []
        let piece = ref([])
        let hit = ref(false)
        let flush = () => {
          if piece.contents->Array.length > 0 {
            pieces->Array.push(piece.contents)
          }
          piece := []
        }
        stroke.raw->Array.forEachWithIndex((q, index) =>
          if index == 0 {
            if Ink.toSegment(q, a, b) < reach {
              hit := true
            } else {
              piece.contents->Array.push(q)
            }
          } else {
            let from = stroke.raw->Array.getUnsafe(index - 1)
            let parts = Math.Int.max(1, Math.Int.ceil(Ink.distance(from, q) /. cutStep))
            for k in 1 to parts {
              let point = Ink.lerp(from, q, Int.toFloat(k) /. Int.toFloat(parts))
              if Ink.toSegment(point, a, b) < reach {
                hit := true
                flush()
              } else {
                piece.contents->Array.push(point)
              }
            }
          }
        )
        if !hit.contents {
          [stroke]
        } else {
          flush()
          pieces
          ->Array.filter(points => lengthOf(points) >= crumb)
          ->Array.map(points => {
            ...stroke,
            id: pieceId(),
            raw: points,
            line: Brush.line(brushOf(stroke), points, settings),
          })
        }
      }
    }
  }

let flipped = (value, a, b) => value == a ? b : a

/** The six lanes as they show: lanes 0 and 1 follow the theme, the others
 * come from the settings. */
let slots = (settings: Ink.settings, theme: string) =>
  Array.fromInitializer(~length=6, index => {
    let (light, dark) = Ink.lane(index, ~settings)
    Color.ofHex(theme == "dark" ? dark : light)
  })

/** The alpha of each of the six lanes as they show. */
let alphas = (settings: Ink.settings, theme: string) =>
  Array.fromInitializer(~length=6, index => {
    let (light, dark) = Ink.lane(index, ~settings)
    Ink.alphaOfColor(theme == "dark" ? dark : light)
  })

let paletteOf = (settings: Ink.settings) => {
  let f = settings.palette[0]->Option.getOr(0)
  let p = settings.palette[1]->Option.getOr(0)
  let family = Palette.families[f]->Option.getOr(Palette.families->Array.getUnsafe(0))
  let palette = family.palettes[p]->Option.getOr(family.palettes->Array.getUnsafe(0))
  (family, palette)
}

let colorsOf = (palette: Palette.palette, pad: t) => {
  let colors = switch palette.dark {
  | Some(dark) if pad.theme == "dark" => dark
  | _ => palette.colors
  }
  colors->Array.mapWithIndex((color, place) =>
    switch Ink.tokenOf(palette.name, place, pad.tokens) {
    | "" => color
    | token => Color.ofHex(token)
    }
  )
}

let context = (pad: t): Rings.context => {
  let settings = pad.settings
  let (_, palette) = paletteOf(settings)
  {
    hand: settings.hand,
    design: settings.design,
    form: settings.form,
    gaps: settings.gaps,
    width: pad.settings.tool == "eraser" ? settings.eraser : settings.width,
    opacity: pad.settings.tool == "eraser" ? 1. : settings.opacity,
    slots: slots(settings, pad.theme),
    alphas: alphas(settings, pad.theme),
    colors: colorsOf(palette, pad),
    fixedPalette: palette.dark != None,
  }
}

/** The key of the tip that the current choice keeps: its lane, or its
 * Teacher place. A Compass color has none. */
let tipKey = (pad: t) =>
  switch (pad.settings.design, pad.settings.picked) {
  | ("compass", Some({cell: Some((f, p, place))})) => {
      let family = Palette.families->Array.getUnsafe(f)
      let palette = family.palettes->Array.getUnsafe(p)
      Some(`${palette.name}:${Int.toString(place)}`)
    }
  | ("compass", Some(_)) => None
  | _ => Some(`lane:${Int.toString(pad.settings.lane)}`)
  }

/** The tip a lane keeps, if it has one. */
let tipOf = (settings: Ink.settings, slot: int) => settings.tips->Dict.get(`lane:${Int.toString(slot)}`)

/** What a new stroke is drawn with: a Compass choice, or the current lane. */
let inkNow = (pad: t): Ink.ink => {
  let ink: Ink.ink = switch (pad.settings.design, pad.settings.picked) {
  | ("compass", Some({cell: Some((f, p, place))})) => {
      let family = Palette.families->Array.getUnsafe(f)
      let palette = family.palettes->Array.getUnsafe(p)
      let hexOf = colors => Color.hex(colors->Array.getUnsafe(place))
      Cell({
        palette: palette.name,
        place,
        light: hexOf(palette.colors),
        dark: hexOf(palette.dark->Option.getOr(palette.colors)),
      })
    }
  | ("compass", Some({color})) => Plain(Color.hex(color))
  | _ => Ink.laneInk(pad.settings.lane, ~settings=pad.settings)
  }
  ink->Ink.faded(pad.settings.opacity)
}

let brushNow = (pad: t) =>
  switch (pad.settings.design, pad.settings.picked) {
  | ("compass", Some({wash: true})) => Brush.watercolor
  | _ => Brush.pen
  }

/** The picture the mounted painter draws of a rectangle of the pad. */
let shoot = (pad: t, ~x, ~y, ~width, ~height, ~scale) =>
  switch (pad.shoots, shot(~x, ~y, ~width, ~height, ~scale)) {
  | (Some(shoots), Some(shot)) => shoots(shot)
  | _ => None
  }

let make = (
  ~settings: option<JSON.t>=?,
  ~onSettings: JSON.t => unit=_ => (),
  ~onTheme: option<string => unit>=?,
): t => {
  // A stroke read from a file takes its order number as its id: an id made
  // here never equals one.
  let count = ref(0)
  let fresh = () => {
    count := count.contents + 1
    `s${count.contents->Int.toString}`
  }
  // Order numbers leave room between two strokes for the pieces a cut leaves,
  // so a piece stays below the strokes drawn after its stroke.
  let spacing = 16
  let orders = ref(0)
  let nextOrder = () => {
    orders := orders.contents + spacing
    orders.contents
  }
  let past: ref<array<array<stroke>>> = ref([])
  let future: ref<array<array<stroke>>> = ref([])
  let freezer = ref(Ink.freezer())
  // The stroke of a held pen: a lift that entered no cell leaves it as a dot.
  let held: ref<option<stroke>> = ref(None)
  // What the eraser cut, since it touched: the strokes before it, to undo.
  let erased: ref<option<array<stroke>>> = ref(None)
  let tells = (pad: t) => onSettings(json(pad.settings))
  let keepsHistory = (pad: t) => {
    pad.undoable = past.contents->Array.length > 0
    pad.redoable = future.contents->Array.length > 0
  }
  let remembers = (pad: t, before: array<stroke>) => {
    past := [...past.contents, before]
    if past.contents->Array.length > 200 {
      past := past.contents->Array.slice(~start=1)
    }
    future := []
    keepsHistory(pad)
  }
  let undo = (pad: t) =>
    switch past.contents->Array.at(-1) {
    | None => ()
    | Some(before) => {
        future := [...future.contents, pad.strokes]
        past := past.contents->Array.slice(~start=0, ~end=past.contents->Array.length - 1)
        stores(pad, before)
        pad.selection = []
        keepsHistory(pad)
      }
    }
  let redo = (pad: t) =>
    switch future.contents->Array.at(-1) {
    | None => ()
    | Some(after) => {
        past := [...past.contents, pad.strokes]
        future := future.contents->Array.slice(~start=0, ~end=future.contents->Array.length - 1)
        stores(pad, after)
        pad.selection = []
        keepsHistory(pad)
      }
    }
  let setting = (pad: t, settings: Ink.settings) => {
    pad.settings = settings
    tells(pad)
  }
  let erases = (pad: t, a: Ink.point, b: Ink.point) => {
    let pieceId = () => fresh()
    stores(pad, pad.strokes->Array.flatMap(stroke => cuts(stroke, a, b, pad.settings.eraser, pad.settings, ~pieceId)))
  }
  let flips = (pad: t, which: Rings.switchItem) => {
    let settings = pad.settings
    switch which {
    | Hand => setting(pad, {...settings, hand: flipped(settings.hand, "right", "left")})
    | Form => setting(pad, {...settings, form: flipped(settings.form, "smooth", "hexagons")})
    | Gaps => setting(pad, {...settings, gaps: !settings.gaps})
    | ThemeSwitch => onTheme->Option.forEach(tell => tell(flipped(pad.theme, "light", "dark")))
    }
  }
  let eraseIsOver = (pad: t) =>
    if pad.settings.tool == "eraser" {
      setting(pad, {...pad.settings, tool: "ink"})
    }
  let setsLaneColor = (pad: t, slot: int, color: Color.t) => {
    let settings = pad.settings
    let hex = Color.hex(color)
    if slot >= 2 {
      let colors = settings.colors->Array.mapWithIndex((one, index) => index == slot - 2 ? hex : one)
      setting(pad, {...settings, colors})
    } else {
      let themeLanes = Array.fromInitializer(~length=2, index =>
        index == slot ? hex : settings.themeLanes[index]->Option.getOr("")
      )
      setting(pad, {...settings, themeLanes})
    }
  }
  let takesTip = (pad: t) =>
    switch tipKey(pad) {
    | None => ()
    | Some(key) =>
      switch pad.settings.tips->Dict.get(key) {
      | Some({width, opacity}) => setting(pad, {...pad.settings, width, opacity})
      | None => {
          let tips = pad.settings.tips->Dict.copy
          tips->Dict.set(key, {width: pad.settings.width, opacity: pad.settings.opacity})
          setting(pad, {...pad.settings, tips})
        }
      }
    }
  let choosesWidth = (pad: t, width, opacity) =>
    if pad.settings.tool == "eraser" {
      setting(pad, {...pad.settings, eraser: width})
    } else {
      let tips = pad.settings.tips->Dict.copy
      tipKey(pad)->Option.forEach(key => tips->Dict.set(key, {width, opacity}))
      setting(pad, {...pad.settings, width, opacity, tips})
    }
  let picksCell = (pad: t, f, p, place) => {
    let family = Palette.families->Array.getUnsafe(f)
    let palette = family.palettes->Array.getUnsafe(p)
    let color = colorsOf(palette, pad)->Array.getUnsafe(place)
    let picked = Some({
      Ink.color,
      cell: palette.dark == None ? None : Some((f, p, place)),
      wash: family.transparent,
    })
    setting(pad, {...pad.settings, picked})
    eraseIsOver(pad)
    takesTip(pad)
  }
  let choosesPalette = (pad: t, f, p) => setting(pad, {...pad.settings, palette: [f, p]})
  let lifts = (pad: t, menu: Rings.t) => {
    switch Rings.choose(menu, context(pad)) {
    | Nothing => ()
    | ChoosesWidth(width, opacity) => choosesWidth(pad, width, opacity)
    | ChoosesSlot(slot, value) => {
        setting(pad, {...pad.settings, lane: slot})
        eraseIsOver(pad)
        value->Option.forEach(color => setsLaneColor(pad, slot, color))
        takesTip(pad)
      }
    | ChoosesCompass(color) => {
        let (family, _) = paletteOf(pad.settings)
        setting(pad, {...pad.settings, picked: Some({color, cell: None, wash: family.transparent})})
        eraseIsOver(pad)
      }
    | ChoosesPalette(f, p) => choosesPalette(pad, f, p)
    | ChoosesCell(f, p, place) => {
        choosesPalette(pad, f, p)
        picksCell(pad, f, p, place)
      }
    | ChoosesHue(hue) => {
        let f = pad.settings.palette[0]->Option.getOr(0)
        let p = pad.settings.palette[1]->Option.getOr(0)
        picksCell(pad, f, p, hue)
      }
    | ChoosesInput(design) => setting(pad, {...pad.settings, design})
    | ChoosesTool(tool) =>
      switch tool {
      | Undo => undo(pad)
      | Redo => redo(pad)
      | Pen => setting(pad, {...pad.settings, tool: "ink"})
      | Paint => setting(pad, {...pad.settings, tool: "paint"})
      | Eraser => setting(pad, {...pad.settings, tool: "eraser"})
      }
    }
    pad.menu = None
  }
  let endsRings = (pad: t, menu: Rings.t) => {
    switch held.contents {
    | Some(stroke) if !menu.acted => {
        let before = pad.strokes
        pad.outcome = "added: a hold with no action"
        stores(pad, [...before, stroke])
        remembers(pad, before)
      }
    | _ => ()
    }
    held := None
  }
  let applies = (pad: t, action: Gesture.action) =>
    switch action {
    | Starts(point) if pad.settings.tool == "eraser" => {
        pad.menu = None
        pad.erasing = Some(point)
        erased := Some(pad.strokes)
        erases(pad, point, point)
      }
    | Starts(point) => {
        pad.menu = None
        freezer := Ink.freezer()
        pad.tail = 0
        pad.points = 1
        pad.live = Some(
          living({
            id: fresh(),
            order: nextOrder(),
            raw: [point],
            ink: inkNow(pad),
            brush: brushNow(pad),
            width: pad.settings.width,
            line: Bezier(freezer.contents.curves),
            area: ?(pad.settings.tool == "paint" ? Some([]) : None),
          }),
        )
      }
    | Extends(point) =>
      switch pad.erasing {
      | Some(last) => {
          erases(pad, last, point)
          pad.erasing = Some(point)
        }
      | None =>
        pad.live->Option.forEach(live =>
          switch live.raw->Array.at(-1) {
          | Some(last) if last.x == point.x && last.y == point.y => ()
          | _ => {
              live.raw->Array.push(point)
              pad.points = live.raw->Array.length
              if !isArea(live) {
                Brush.freezes(brushOf(live), freezer.contents, live.raw, pad.settings, ~lifted=false)
                pad.tail = freezer.contents.tail
              }
            }
          }
        )
      }
    | Discards => {
        pad.outcome = "discarded by the hold"
        held :=
          pad.live->Option.flatMap(live =>
            isArea(live) ? None : live.raw[0]->Option.map(first => {...live, raw: [first], line: Single(first)})
          )
        // The eraser cut at its first touch: a held pen leaves no change.
        erased.contents->Option.forEach(before => stores(pad, before))
        erased := None
        pad.erasing = None
        pad.live = None
        pad.tail = 0
        pad.points = 0
      }
    | Ends if pad.erasing != None => {
        pad.outcome = "no ink: eraser"
        pad.erasing = None
        erased.contents->Option.forEach(before => {
          let now = pad.strokes
          let changed =
            before->Array.length != now->Array.length ||
              before->Array.someWithIndex((stroke, index) => stroke !== now->Array.getUnsafe(index))
          if changed {
            remembers(pad, before)
          }
        })
        erased := None
      }
    | Ends =>
      pad.live->Option.forEach(live => {
        let raw = live.raw->Array.copy
        let before = pad.strokes
        let line: Ink.line = switch (isArea(live), raw) {
        | (true, _) => Straight(raw)
        | (false, [one]) => Single(one)
        | _ => {
            Brush.freezes(brushOf(live), freezer.contents, raw, pad.settings, ~lifted=true)
            Bezier(freezer.contents.curves)
          }
        }
        pad.live = None
        pad.tail = 0
        pad.points = 0
        pad.outcome = isArea(live) ? "added: paint area" : "added"
        stores(pad, [...before, {...live, raw, line}])
        remembers(pad, before)
      })
    // A tap clears a selection, wherever it lands, and selects nothing: a
    // loop selects.
    | Taps(_) => pad.selection = []
    // While something is selected, any drag moves the selection. Any other
    // drag, on ink or not, records its path until it chooses: a scroll
    // starts from there, and a loop keeps the path from where the finger
    // touched. A touch never selects a stroke.
    | Grabs(at) =>
      pad.menu = None
      pad.hand = if pad.selection->Array.length > 0 {
        Moving
      } else {
        pad.scrub = [{x: at.x, y: at.y, p: 1.}]
        pad.scrubTip = None
        Undecided
      }
    | Decides(Scroll) if pad.hand == Undecided => {
        pad.hand = Scrolling
        pad.scrub = []
        pad.scrubTip = None
      }
    | Decides(Loop) if pad.hand == Undecided => pad.hand = Circling
    | Decides(_) => ()
    | Drags(delta) if pad.hand == Scrolling => pad.view = {...pad.view, y: pad.view.y -. delta.y}
    | Drags(delta) if pad.hand == Circling || pad.hand == Undecided =>
      switch pad.scrub->Array.at(-1) {
      | Some(last) => {
          // The finger draws a loop: what it circles is selected when it lifts.
          let tip = pad.scrubTip->Option.getOr(last)
          let next: Ink.point = {x: tip.x +. delta.x, y: tip.y +. delta.y, p: 1.}
          pad.scrubTip = Some(next)
          if Ink.distance(next, last) >= step /. pad.view.zoom {
            pad.scrub = [...pad.scrub, next]
          }
        }
      | None => ()
      }
    | Drags(_) if pad.hand == Lifted => ()
    | Drags(delta) => pad.moved = {x: pad.moved.x +. delta.x, y: pad.moved.y +. delta.y}
    | Drops(speed) if pad.hand == Scrolling => {
        pad.hand = Lifted
        pad.scrub = []
        if Math.abs(speed.y) > fastest {
          pad.glide = Some(-.speed.y /. pad.view.zoom)
        }
      }
    | Drops(_) if pad.hand != Moving => {
        let circled = pad.hand == Circling
        pad.hand = Lifted
        if circled && pad.scrub->Array.length > 0 {
          pad.scrubTip->Option.forEach(tip => pad.scrub = [...pad.scrub, tip])
          pad.selection = circles(pad)
          pad.loopEnd = pad.scrub->Array.at(-1)
        }
        pad.scrub = []
        pad.scrubTip = None
      }
    | Drops(_) => {
        let {x: dx, y: dy} = pad.moved
        pad.hand = Lifted
        pad.moved = {x: 0., y: 0.}
        if dx != 0. || dy != 0. {
          let before = pad.strokes
          let selected = Set.fromArray(pad.selection)
          stores(
            pad,
            pad.strokes->Array.map(stroke =>
              selected->Set.has(stroke.id)
                ? {
                    ...stroke,
                    raw: stroke.raw->Array.map(point => Ink.translate(point, dx, dy)),
                    line: Ink.moved(lineOf(stroke, pad.settings), dx, dy),
                    area: ?(
                      stroke.area->Option.map(area =>
                        area->Array.map(
                          cut => {
                            ...cut,
                            a: Ink.translate(cut.a, dx, dy),
                            b: Ink.translate(cut.b, dx, dy),
                          },
                        )
                      )
                    ),
                  }
                : stroke
            ),
          )
          remembers(pad, before)
          pad.loopEnd = pad.loopEnd->Option.map(end => Ink.translate(end, dx, dy))
        }
      }
    | Views(view) => pad.view = view
    | Rings(at) => pad.menu = Some(Rings.opens(at, context(pad)))
    | Navigates(at, t) =>
      pad.menu->Option.forEach(menu => {
        let (next, flip) = Rings.navigate(menu, at, context(pad), ~t)
        pad.menu = Some(next)
        flip->Option.forEach(which => flips(pad, which))
      })
    | Chooses =>
      pad.menu->Option.forEach(menu => {
        endsRings(pad, menu)
        lifts(pad, menu)
      })
    | Closes => {
        pad.menu->Option.forEach(menu => endsRings(pad, menu))
        pad.menu = None
      }
    }
  carve(({derived}) => {
    strokes: freeze([]),
    live: None,
    tail: 0,
    points: 0,
    selection: [],
    selectionBox: derived(selectionBoxOf),
    loopEnd: None,
    pane: {width: 1000., height: 800.},
    crossAt: derived(crossOf),
    view: origin,
    menu: None,
    settings: settings->Option.mapOr(Ink.defaults, read),
    theme: "light",
    effect: [],
    backdrop: None,
    glaze: false,
    tokens: Ink.noTokens,
    undoable: false,
    redoable: false,
    erasing: None,
    outcome: "",
    gesture: Idle,
    hand: Lifted,
    glide: None,
    moved: {x: 0., y: 0.},
    scrub: [],
    scrubTip: None,
    themeSwitch: onTheme != None,
    takes: derived(pad =>
      event =>
        batch(() => {
          switch event {
          | Gesture.Down(_) => pad.glide = None
          | _ => ()
          }
          let (next, actions) = Gesture.step(pad.gesture, event, pad.view)
          pad.gesture = next
          actions->Array.forEach(action => applies(pad, action))
        })
    ),
    glides: derived(pad =>
      ms =>
        batch(
          () =>
            pad.glide->Option.forEach(
              speed => {
                let view = {...pad.view, y: pad.view.y +. speed *. ms}
                let slower = speed *. Math.exp(-.ms /. friction)
                pad.glide = Math.abs(slower *. view.zoom) < slowest ? None : Some(slower)
                pad.view = view
              },
            ),
        )
    ),
    deletes: derived(pad =>
      () =>
        batch(() => {
          let before = pad.strokes
          stores(pad, pad.strokes->Array.filter(stroke => !(pad.selection->Array.includes(stroke.id))))
          pad.selection = []
          remembers(pad, before)
        })
    ),
    sets: derived(pad =>
      settings => {
        pad.settings = settings
        tells(pad)
      }
    ),
    loads: derived(pad =>
      strokes =>
        batch(() => {
          past := []
          future := []
          keepsHistory(pad)
          orders :=
            strokes->Array.reduce(0, (most, stroke) => Math.Int.max(most, stroke.order->Option.getOr(0)))
          pad.selection = []
          pad.live = None
          pad.points = 0
          stores(pad, strokes)
        })
    ),
    // A frozen backdrop keeps its images as they are, with no proxy: the GPU
    // reads no proxy.
    lays: derived(pad => backdrop => pad.backdrop = backdrop->Option.map(freeze)),
    shoots: None,
    snapshot: derived(pad =>
      (~x, ~y, ~width, ~height, ~scale) =>
        Promise.resolve(shoot(pad, ~x, ~y, ~width, ~height, ~scale))
    ),
    clears: derived(pad =>
      () =>
        batch(() => {
          stores(pad, [])
          pad.live = None
          pad.tail = 0
          pad.points = 0
          pad.selection = []
          pad.scrub = []
          pad.scrubTip = None
          pad.gesture = Idle
          pad.menu = None
          pad.erasing = None
          past := []
          future := []
          keepsHistory(pad)
        })
    ),
  })
}
