open Tilia

// The pad: my strokes, the selection, the view and the settings. Pointer
// events go through the gestures, and their actions change the pad. The
// storage is given: the browser's in the app, a fake one in the scenarios.
// Only the settings are kept: a reload starts a blank page.

type stroke = {id: string, raw: array<Ink.point>}

type storage = {read: string => option<string>, write: (string, string) => unit}

type t = {
  mutable strokes: array<stroke>,
  /** The stroke the pen draws now. */
  mutable live: option<stroke>,
  /** The ids of the selected strokes: one ink group. */
  mutable selection: array<string>,
  mutable view: Gesture.view,
  mutable settings: Ink.settings,
  mutable gesture: Gesture.state,
  /** A drag moves the selection. */
  mutable dragging: bool,
  /** The pad takes a pointer event. */
  takes: Gesture.event => unit,
  deletes: unit => unit,
  sets: Ink.settings => unit,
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
    Some({settings: merged(Ink.defaults, value.settings)})
  } catch {
  | _ => None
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
    | Starts(point) => pad.live = Some({id: fresh(), raw: [point]})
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
        pad.strokes = [...pad.strokes, {id: live.id, raw: live.raw->Array.copy}]
        saves(pad)
      })
    | Taps(at) =>
      pad.selection = switch strokeAt(pad, at) {
      | Some(stroke) => group(pad.strokes, stroke)
      | None => []
      }
    | Grabs(at) =>
      switch strokeAt(pad, at) {
      | Some(stroke) => {
          if !(pad.selection->Array.includes(stroke.id)) {
            pad.selection = group(pad.strokes, stroke)
          }
          pad.dragging = true
        }
      | None => pad.dragging = false
      }
    | Drags(delta) =>
      if pad.dragging {
        pad.strokes = pad.strokes->Array.map(stroke =>
          pad.selection->Array.includes(stroke.id)
            ? {
                ...stroke,
                raw: stroke.raw->Array.map(point => {...point, x: point.x +. delta.x, y: point.y +. delta.y}),
              }
            : stroke
        )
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
    gesture: Idle,
    dragging: false,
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
    clears: derived(pad =>
      () => {
        pad.strokes = []
        pad.live = None
        pad.selection = []
        pad.gesture = Idle
      }
    ),
  })
}
