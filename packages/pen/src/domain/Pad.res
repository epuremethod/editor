open Tilia

// The pad: my strokes, the selection, the view and the settings. Pointer
// events go through the gestures, and their actions change the pad. The
// storage is given: the browser's in the app, a fake one in the scenarios.
// Only the settings are kept: a reload starts a blank page.

/** `color` is the stroke's slot, 0 to 5: an older stroke has none, and
 * reads as slot 0. */
type stroke = {id: string, raw: array<Ink.point>, color?: int}

type storage = {read: string => option<string>, write: (string, string) => unit}

type t = {
  mutable strokes: array<stroke>,
  /** The stroke the pen draws now. */
  mutable live: option<stroke>,
  /** The ids of the selected strokes: one ink group. */
  mutable selection: array<string>,
  mutable view: Gesture.view,
  mutable settings: Ink.settings,
  /** The slot a new stroke takes. */
  mutable color: int,
  mutable gesture: Gesture.state,
  /** A drag moves the selection. */
  mutable dragging: bool,
  /** A drag from empty paper: the finger's loop, in pad units. The strokes
   * it circles are selected. */
  mutable scrub: array<Ink.point>,
  /** Where the finger is now: the loop keeps a point only every few pixels. */
  mutable scrubTip: option<Ink.point>,
  /** The pad takes a pointer event. */
  takes: Gesture.event => unit,
  deletes: unit => unit,
  sets: Ink.settings => unit,
  /** A dot chooses the slot of the next stroke, and gives it to the
   * selection. */
  chooses: int => unit,
  /** A free slot, 2 to 5, takes a "#rrggbb" from the color picker: its
   * strokes follow. */
  recolors: (int, string) => unit,
  /** A blank page. */
  clears: unit => unit,
}

let key = "scribble.settings"

/** Strokes this close, in pad units, are one ink group. */
let gap = 12.

/** A tap this close to a stroke, in CSS pixels, selects it. */
let touch = 14.

/** The view never goes past the top left corner. */
let kept = (view: Gesture.view): Gesture.view => {...view, x: Math.max(0., view.x), y: Math.max(0., view.y)}

let origin: Gesture.view = {x: 0., y: 0., zoom: 1.}

type saved = {settings: Ink.settings}

/** The defaults, with what was saved over them: an older pad may lack a
 * setting. */
let merged: (Ink.settings, Ink.settings) => Ink.settings = %raw(`(defaults, saved) => ({...defaults, ...saved})`)

external json: 'a => JSON.t = "%identity"
external cast: JSON.t => 'a = "%identity"

let decode = (text: string): option<saved> =>
  try {
    let value: saved = JSON.parseOrThrow(text)->cast
    let settings = merged(Ink.defaults, value.settings)
    Some({settings: {...settings, colors: Ink.readColors(json(settings.colors))}})
  } catch {
  | _ => None
  }

/** A stroke's slot: none, or one out of range, is slot 0. */
let slot = (stroke: stroke) =>
  switch stroke.color {
  | Some(color) if color >= 0 && color < Ink.slots && Math.floor(Int.toFloat(color)) == Int.toFloat(color) => color
  | _ => 0
  }

/** The strokes near `first`, and near those, and so on: one ink group. */
let group = (strokes: array<stroke>, first: stroke) => {
  let boxes = strokes->Array.map(stroke => (stroke.id, Ink.bounds(stroke.raw)))
  let inside = [first.id]
  let rec grows = () => {
    let added =
      boxes->Array.filter(((id, box)) =>
        !(inside->Array.includes(id)) &&
        boxes->Array.some(((other, near)) => inside->Array.includes(other) && Ink.near(box, near, gap))
      )
    if added->Array.length > 0 {
      added->Array.forEach(((id, _)) => inside->Array.push(id))
      grows()
    }
  }
  grows()
  // In the order of the strokes, so a selection reads the same each time.
  strokes->Array.filter(stroke => inside->Array.includes(stroke.id))->Array.map(stroke => stroke.id)
}

/** The stroke under a point of the pad, if any: the nearest one. */
/** The point is inside the loop (ray casting): the loop closes from its
 * last point back to its first. */
let inside = (loop: array<Ink.point>, point: Ink.point) => {
  let count = loop->Array.length
  let within = ref(false)
  for index in 0 to count - 1 {
    let a = loop->Array.getUnsafe(index)
    let b = loop->Array.getUnsafe(index == 0 ? count - 1 : index - 1)
    if a.y > point.y != (b.y > point.y) && point.x < (b.x -. a.x) *. (point.y -. a.y) /. (b.y -. a.y) +. a.x {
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

/** The strokes the loop circles, in their order. */
let circles = (pad: t) => {
  let box = Ink.bounds(pad.scrub)
  pad.strokes->Array.filter(stroke => circled(pad.scrub, stroke.raw, ~box))->Array.map(stroke => stroke.id)
}

/** The loop keeps a point only this far from the last one, in CSS pixels,
 * and selects again every few points it keeps. */
let step = 4.
let every = 4

let strokeAt = (pad: t, at: Gesture.spot) => {
  let point: Ink.point = {x: at.x, y: at.y, p: 1.}
  let reach = touch /. pad.view.zoom
  pad.strokes
  ->Array.map(stroke => (stroke, Ink.reach(stroke.raw, point)))
  ->Array.filter(((_, distance)) => distance <= reach)
  ->Array.reduce(None, (best, (stroke, distance)) =>
    switch best {
    | Some((_, nearest)) if nearest <= distance => best
    | _ => Some((stroke, distance))
    }
  )
  ->Option.map(((stroke, _)) => stroke)
}

let make = (~storage: storage): t => {
  let saved = storage.read(key)->Option.flatMap(decode)
  let count = ref(0)
  let fresh = () => {
    count := count.contents + 1
    count.contents->Int.toString
  }
  let saves = (pad: t) =>
    storage.write(
      key,
      JSON.stringify(json({settings: pad.settings})),
    )
  let applies = (pad: t, action: Gesture.action) =>
    switch action {
    | Starts(point) => pad.live = Some({id: fresh(), raw: [point], color: pad.color})
    | Extends(point) =>
      pad.live->Option.forEach(live =>
        switch live.raw->Array.at(-1) {
        | Some(last) if last.x == point.x && last.y == point.y => ()
        | _ => live.raw->Array.push(point)
        }
      )
    | Ends =>
      pad.live->Option.forEach(live => {
        pad.live = None
        pad.strokes = [...pad.strokes, {...live, raw: live.raw->Array.copy}]
        saves(pad)
      })
    // A tap clears a selection, wherever it lands. With nothing selected, a
    // tap on a stroke selects its ink group.
    | Taps(at) =>
      pad.selection = switch (pad.selection, strokeAt(pad, at)) {
      | ([], Some(stroke)) => group(pad.strokes, stroke)
      | _ => []
      }
    // A drag moves the selection, from wherever it starts. With nothing
    // selected, a drag from a stroke moves its group, and a drag from empty
    // paper circles what it selects.
    | Grabs(at) =>
      switch (pad.selection, strokeAt(pad, at)) {
      | ([], Some(stroke)) => {
          pad.selection = group(pad.strokes, stroke)
          pad.dragging = true
        }
      | ([], None) => {
          pad.dragging = false
          pad.scrub = [{x: at.x, y: at.y, p: 1.}]
          pad.scrubTip = None
        }
      | _ => pad.dragging = true
      }
    | Drags(delta) if !pad.dragging =>
      switch pad.scrub->Array.at(-1) {
      | Some(last) => {
          // The finger draws a loop: what it circles is selected, as it goes,
          // every few points it keeps, and once more when it lifts.
          let tip = pad.scrubTip->Option.getOr(last)
          let next: Ink.point = {x: tip.x +. delta.x, y: tip.y +. delta.y, p: 1.}
          pad.scrubTip = Some(next)
          if Ink.distance(next, last) >= step /. pad.view.zoom {
            pad.scrub = [...pad.scrub, next]
            if pad.scrub->Array.length->mod(every) == 0 {
              pad.selection = circles(pad)
            }
          }
        }
      | None => ()
      }
    | Drags(delta) =>
      if pad.dragging {
        // The selection stops at the top left corner: nothing goes where the
        // view cannot go.
        let box =
          pad.strokes
          ->Array.filter(stroke => pad.selection->Array.includes(stroke.id))
          ->Array.flatMap(stroke => stroke.raw)
          ->Ink.bounds
        let dx = Math.max(delta.x, -.box.left)
        let dy = Math.max(delta.y, -.box.top)
        pad.strokes = pad.strokes->Array.map(stroke =>
          pad.selection->Array.includes(stroke.id)
            ? {
                ...stroke,
                raw: stroke.raw->Array.map(point => {...point, x: point.x +. dx, y: point.y +. dy}),
              }
            : stroke
        )
      }
    | Drops if !pad.dragging => {
        if pad.scrub->Array.length > 0 {
          pad.scrubTip->Option.forEach(tip => pad.scrub = [...pad.scrub, tip])
          pad.selection = circles(pad)
        }
        pad.scrub = []
        pad.scrubTip = None
      }
    | Drops =>
      if pad.dragging {
        pad.dragging = false
        saves(pad)
      }
    | Views(view) => pad.view = kept(view)
    }
  carve(({derived}) => {
    strokes: [],
    live: None,
    selection: [],
    view: origin,
    settings: saved->Option.mapOr(Ink.defaults, saved => saved.settings),
    color: 0,
    gesture: Idle,
    dragging: false,
    scrub: [],
    scrubTip: None,
    takes: derived(pad =>
      event =>
        batch(() => {
          let (next, actions) = Gesture.step(pad.gesture, event, pad.view)
          pad.gesture = next
          actions->Array.forEach(action => applies(pad, action))
          // The view is kept when the fingers lift.
          switch (next, event) {
          | (Lingering(_) | Idle, Up({kind: Touch}) | Cancel({kind: Touch})) => saves(pad)
          | _ => ()
          }
        })
    ),
    deletes: derived(pad =>
      () => {
        pad.strokes = pad.strokes->Array.filter(stroke => !(pad.selection->Array.includes(stroke.id)))
        pad.selection = []
        saves(pad)
      }
    ),
    sets: derived(pad =>
      settings => {
        pad.settings = settings
        saves(pad)
      }
    ),
    chooses: derived(pad =>
      slot =>
        if slot >= 0 && slot < Ink.slots {
          pad.color = slot
          if pad.selection->Array.length > 0 {
            pad.strokes = pad.strokes->Array.map(stroke =>
              pad.selection->Array.includes(stroke.id) ? {...stroke, color: slot} : stroke
            )
          }
        }
    ),
    recolors: derived(pad =>
      (slot, color) =>
        if slot >= 2 && slot < Ink.slots && Ink.rgb(color) {
          pad.settings = Ink.recolored(pad.settings, slot, color)
          saves(pad)
        }
    ),
    clears: derived(pad =>
      () => {
        pad.strokes = []
        pad.live = None
        pad.selection = []
        pad.scrub = []
        pad.scrubTip = None
        pad.gesture = Idle
      }
    ),
  })
}
