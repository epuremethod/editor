// Paints the ink on layers, as the Pen page's Painting part says: the cost of
// a pen move does not grow with the number of strokes. Under a page the app
// gives, a transparent finished canvas holds every finished stroke, with a
// margin around the view so that a pan shows no blank area, a live
// group holds the stroke under the pen, and a moving layer holds a selection
// that moves. An R-tree on the boxes finds the strokes of a zone, and only
// that zone redraws. The painter watches the pad and owns these canvases.

type entry = {
  stroke: Pad.stroke,
  box: Rtree.box,
  path: Canvas.path,
  /** Its area and order: areas first, then the order of the strokes. */
  isArea: bool,
  order: int,
}

type t = {
  pad: Pad.t,
  host: Dom.element,
  finished: Dom.element,
  group: Dom.element,
  frozen: Dom.element,
  tail: Dom.element,
  moving: Dom.element,
  scratch: Dom.element,
  mutable entries: Dict.t<entry>,
  tree: Rtree.t<string>,
  /** The strokes the entries were last synced with, and the widest ink. */
  mutable lastStrokes: array<Pad.stroke>,
  mutable maxWidth: float,
  /** The view the finished canvas was rendered at. */
  mutable rendered: Gesture.view,
  mutable ratio: float,
  mutable width: float,
  mutable height: float,
  /** The margin around the view on the finished canvas, in device pixels. */
  mutable mx: float,
  mutable my: float,
  /** The ids that left the finished canvas because they are moving. */
  mutable carried: array<string>,
  /** The curves of the live stroke the frozen canvas already holds. */
  mutable drawn: int,
  mutable liveId: string,
  /** Colors of the theme lanes, read from the page. */
  mutable text: string,
  mutable accent: string,
  mutable looks: string,
  mutable stops: array<unit => unit>,
}

let number = (value: float) => value->Float.toString

/** The finished canvas is this part of the view larger on each side. */
let margin = 0.25

/** iOS has limited a canvas to about this many pixels. */
let mostPixels = 16_700_000.

/** A view of `w` by `h` device pixels has this margin, as a part of the view:
 * smaller when the canvas would pass the limit. */
let marginOf = (w, h) =>
  w *. h <= 0. ? margin : Math.max(0., Math.min(margin, (Math.sqrt(mostPixels /. (w *. h)) -. 1.) /. 2.))

/** When the view is this part of the margin away, the pixels shift back. */
let nearTheEnd = 0.75

/** Two fingers never keep the same distance: a small change of zoom is still
 * a pan. */
let panWobble = 0.04

/** A canvas: the view its pixels show, where the view starts on it, and its
 * size, in device pixels. */
type place = {view: Gesture.view, mx: float, my: float, w: float, h: float}

/** The finished canvas, as it was rendered. */
let finishedPlace = (painter: t) => {
  view: painter.rendered,
  mx: painter.mx,
  my: painter.my,
  w: Canvas.getWidth(painter.finished)->Int.toFloat,
  h: Canvas.getHeight(painter.finished)->Int.toFloat,
}

/** A canvas of the size of the view, with no margin. */
let viewPlace = (painter: t, view: Gesture.view) => {
  view,
  mx: 0.,
  my: 0.,
  w: painter.width *. painter.ratio,
  h: painter.height *. painter.ratio,
}

/** The transform that puts pad units on a canvas. */
let puts = (ctx, painter: t, place: place) => {
  let k = place.view.zoom *. painter.ratio
  Canvas.setTransform(ctx, k, 0., 0., k, -.place.view.x *. k +. place.mx, -.place.view.y *. k +. place.my)
}

let blend = (pad: Pad.t) => pad.theme == "dark" ? "screen" : "multiply"

/** The colors of the theme lanes, read from the page when it has them. */
let readsTheme = (painter: t) => {
  let (light, dark) = Ink.text
  let fallback = painter.pad.theme == "dark" ? dark : light
  let read = Canvas.cssVar(painter.host, "--white")
  painter.text = read == "" ? fallback : read
  let read = Canvas.cssVar(painter.host, "--cyan")
  painter.accent = read == "" ? Ink.accent : read
}

let colorOf = (painter: t, ink: option<Ink.ink>) => {
  let pad = painter.pad
  let theme = pad.theme
  let settings = pad.settings
  // A stroke's alpha is laid over the whole stroke, as a brush's opacity is.
  switch ink {
  | None => painter.text
  | Some(Plain(color)) => Ink.opaque(color)
  | Some(Cell({light, dark})) => Ink.opaque(theme == "dark" ? dark : light)
  | Some(Lane({lane, light, dark})) =>
    if settings.scope == "global" {
      switch lane {
      | 0 => painter.text
      | 1 => painter.accent
      | _ => Ink.opaque(settings.colors[lane - 2]->Option.getOr(light))
      }
    } else {
      Ink.opaque(theme == "dark" ? dark : light)
    }
  }
}

/** The looks: what changes every stroke's color or width at once. */
let looksOf = (pad: Pad.t) => {
  let settings = pad.settings
  `${pad.theme}|${settings.scope}|${settings.width->Float.toString}|${settings.colors->Array.join(",")}|${settings.fixed->Array.join(",")}`
}

/** A stroke's effective opacity: its brush's, times its ink's alpha. An
 * unknown brush draws as pen@1. */
let opacityOf = (painter: t, stroke: Pad.stroke) =>
  Brush.drawing(Pad.brushOf(stroke)).opacity *.
  stroke.ink->Option.mapOr(1., ink => Ink.alphaOf(ink, ~theme=painter.pad.theme))

let effective = (painter: t, stroke: Pad.stroke) => Pad.widthOf(stroke, painter.pad.settings)

let lays = (painter: t, ctx, entry: entry) => {
  let stroke = entry.stroke
  let color = colorOf(painter, stroke.ink)
  switch stroke.area {
  | Some(_) => {
      Canvas.fillStyle(ctx, color)
      Canvas.fillPath(ctx, entry.path)
    }
  | None => {
      Canvas.strokeStyle(ctx, color)
      Canvas.lineWidth(ctx, effective(painter, stroke))
      Canvas.lineCap(ctx, "round")
      Canvas.lineJoin(ctx, "round")
      Canvas.strokePath(ctx, entry.path)
    }
  }
}

/** The part of a device-pixel rectangle inside the canvas, in whole pixels. */
let clampZone = (place: place, zone: Rtree.box): Rtree.box => {
  left: Math.max(0., Math.floor(zone.left)),
  top: Math.max(0., Math.floor(zone.top)),
  right: Math.min(place.w, Math.ceil(zone.right)),
  bottom: Math.min(place.h, Math.ceil(zone.bottom)),
}

/** A box of the pad, in device pixels of a canvas. */
let toPixels = (painter: t, place: place, box: Rtree.box): Rtree.box => {
  let k = place.view.zoom *. painter.ratio
  {
    left: (box.left -. place.view.x) *. k +. place.mx,
    top: (box.top -. place.view.y) *. k +. place.my,
    right: (box.right -. place.view.x) *. k +. place.mx,
    bottom: (box.bottom -. place.view.y) *. k +. place.my,
  }
}

/** A stroke's box with its ink's half width. */
let inked = (painter: t, entry: entry): Rtree.box => {
  let half = effective(painter, entry.stroke) /. 2. +. 1.
  {
    left: entry.box.left -. half,
    top: entry.box.top -. half,
    right: entry.box.right +. half,
    bottom: entry.box.bottom +. half,
  }
}

/** Lays a watercolor stroke whole on the scratch layer, then that layer on
 * the canvas at the brush's opacity, inside its own box and the zone. */
let washes = (painter: t, ctx, place: place, entry: entry, zone: Rtree.box) => {
  let scratch = Canvas.context(painter.scratch, "2d")
  let box = clampZone(place, toPixels(painter, place, inked(painter, entry)))
  let left = Math.max(box.left, zone.left)
  let top = Math.max(box.top, zone.top)
  let right = Math.min(box.right, zone.right)
  let bottom = Math.min(box.bottom, zone.bottom)
  if right > left && bottom > top {
    Canvas.save(scratch)
    puts(scratch, painter, place)
    lays(painter, scratch, entry)
    Canvas.restore(scratch)
    Canvas.save(ctx)
    Canvas.setTransform(ctx, 1., 0., 0., 1., 0., 0.)
    Canvas.globalAlpha(ctx, opacityOf(painter, entry.stroke))
    Canvas.composite(ctx, blend(painter.pad))
    Canvas.drawPart(ctx, painter.scratch, left, top, right -. left, bottom -. top, left, top, right -. left, bottom -. top)
    Canvas.restore(ctx)
    Canvas.save(scratch)
    Canvas.setTransform(scratch, 1., 0., 0., 1., 0., 0.)
    Canvas.clearRect(scratch, left, top, right -. left, bottom -. top)
    Canvas.restore(scratch)
  }
}

/** A paint area: filled on the scratch layer, so a cut removes only this
 * area, then laid on the canvas. */
let fills = (painter: t, ctx, place: place, entry: entry, cuts: array<Ink.cut>, zone: Rtree.box) => {
  let scratch = Canvas.context(painter.scratch, "2d")
  let box = clampZone(place, toPixels(painter, place, inked(painter, entry)))
  let left = Math.max(box.left, zone.left)
  let top = Math.max(box.top, zone.top)
  let right = Math.min(box.right, zone.right)
  let bottom = Math.min(box.bottom, zone.bottom)
  if right > left && bottom > top {
    Canvas.save(scratch)
    puts(scratch, painter, place)
    lays(painter, scratch, entry)
    Canvas.composite(scratch, "destination-out")
    Canvas.lineCap(scratch, "round")
    cuts->Array.forEach(cut => {
      Canvas.lineWidth(scratch, cut.width)
      Canvas.beginPath(scratch)
      Canvas.moveTo(scratch, cut.a.x, cut.a.y)
      Canvas.lineTo(scratch, cut.b.x +. 0.01, cut.b.y)
      Canvas.stroke(scratch)
    })
    Canvas.restore(scratch)
    Canvas.save(ctx)
    Canvas.setTransform(ctx, 1., 0., 0., 1., 0., 0.)
    let opacity = opacityOf(painter, entry.stroke)
    if opacity < 1. {
      Canvas.globalAlpha(ctx, opacity)
      Canvas.composite(ctx, blend(painter.pad))
    }
    Canvas.drawPart(ctx, painter.scratch, left, top, right -. left, bottom -. top, left, top, right -. left, bottom -. top)
    Canvas.restore(ctx)
    Canvas.save(scratch)
    Canvas.setTransform(scratch, 1., 0., 0., 1., 0., 0.)
    Canvas.clearRect(scratch, left, top, right -. left, bottom -. top)
    Canvas.restore(scratch)
  }
}

/** Draws one stroke at the canvas's view, inside a zone in device pixels. */
let drawsStroke = (painter: t, ctx, place: place, entry: entry, zone: Rtree.box) =>
  switch entry.stroke.area {
  | Some(cuts) => fills(painter, ctx, place, entry, cuts, zone)
  | None =>
    if opacityOf(painter, entry.stroke) < 1. {
      washes(painter, ctx, place, entry, zone)
    } else {
      Canvas.save(ctx)
      puts(ctx, painter, place)
      lays(painter, ctx, entry)
      Canvas.restore(ctx)
    }
  }

/** The strokes of a zone, areas first and then in time order. */
let ofZone = (painter: t, zone: Rtree.box) =>
  painter.tree
  ->Rtree.search(zone)
  ->Array.filterMap(id => painter.entries->Dict.get(id))
  ->Array.toSorted((a, b) =>
    a.isArea == b.isArea
      ? Int.toFloat(a.order) -. Int.toFloat(b.order)
      : a.isArea
      ? -1.
      : 1.
  )

/** Clips to a zone of the view, in pad units, clears it, and draws its
 * strokes again. */
let redrawsZone = (painter: t, box: Rtree.box) => {
  let ctx = Canvas.context(painter.finished, "2d")
  let place = finishedPlace(painter)
  let zone = clampZone(place, toPixels(painter, place, box))
  if zone.right > zone.left && zone.bottom > zone.top {
    Canvas.save(ctx)
    Canvas.setTransform(ctx, 1., 0., 0., 1., 0., 0.)
    Canvas.beginPath(ctx)
    Canvas.rect(ctx, zone.left, zone.top, zone.right -. zone.left, zone.bottom -. zone.top)
    Canvas.clip(ctx)
    Canvas.clearRect(ctx, zone.left, zone.top, zone.right -. zone.left, zone.bottom -. zone.top)
    // Strokes that touch the zone by their inked box, not their bare box.
    let wide = Math.max(painter.maxWidth, painter.pad.settings.width)
    let reach: Rtree.box = {
      left: box.left -. wide,
      top: box.top -. wide,
      right: box.right +. wide,
      bottom: box.bottom +. wide,
    }
    ofZone(painter, reach)->Array.forEach(entry => drawsStroke(painter, ctx, place, entry, zone))
    Canvas.restore(ctx)
  }
}

/** The whole of a canvas, in pad units. */
let extentOf = (painter: t, place: place): Rtree.box => {
  let k = place.view.zoom *. painter.ratio
  let left = place.view.x -. place.mx /. k
  let top = place.view.y -. place.my /. k
  {left, top, right: left +. place.w /. k, bottom: top +. place.h /. k}
}

/** The whole canvas, again: a change of theme, of size or of zoom. */
let redrawsAll = (painter: t) => {
  let view = painter.pad.view
  painter.rendered = view
  Canvas.setStyle(painter.finished, "transform", "none")
  Canvas.setClass(painter.host, "scribble__ink--dark", painter.pad.theme == "dark")
  redrawsZone(painter, extentOf(painter, finishedPlace(painter)))
}

let entryOf = (painter: t, stroke: Pad.stroke): entry => {
  let line = Pad.lineOf(stroke, painter.pad.settings)
  {
    stroke,
    box: Ink.lineBox(line),
    path: Canvas.path(Ink.pathOf(line)),
    isArea: stroke.area != None,
    order: stroke.order->Option.getOr(0),
  }
}

/** Adds a stroke to the entries and to the R-tree. */
let enters = (painter: t, stroke: Pad.stroke) => {
  let entry = entryOf(painter, stroke)
  painter.maxWidth = Math.max(painter.maxWidth, effective(painter, stroke))
  painter.entries->Dict.set(stroke.id, entry)
  painter.tree->Rtree.insert(entry.box, stroke.id)
  entry
}

let leaves = (painter: t, entry: entry) => {
  painter.tree->Rtree.remove(entry.box, entry.stroke.id)
  painter.entries->Dict.delete(entry.stroke.id)
}

let union = (zone: option<Rtree.box>, box: Rtree.box) =>
  switch zone {
  | None => Some(box)
  | Some(zone) => Some(Rtree.union(zone, box))
  }

/** What changed in the strokes, since the entries were made: the zones to
 * redraw, or nothing but one new stroke on top. */
let syncsStrokes = (painter: t) => {
  let carried = painter.carried
  let strokes = painter.pad.strokes
  let zone = ref(None)
  let top = ref(None)
  let extra = ref(0)
  let seen = Dict.make()
  strokes->Array.forEach(stroke =>
    if !(carried->Array.includes(stroke.id)) {
      seen->Dict.set(stroke.id, true)
      switch painter.entries->Dict.get(stroke.id) {
      | Some(entry) if entry.stroke === stroke => ()
      | Some(entry) => {
          zone := union(zone.contents, inked(painter, entry))
          leaves(painter, entry)
          let next = enters(painter, stroke)
          zone := union(zone.contents, inked(painter, next))
          extra := extra.contents + 1
        }
      | None => {
          let next = enters(painter, stroke)
          switch top.contents {
          | None => top := Some(next)
          | Some(_) => extra := extra.contents + 1
          }
          zone := union(zone.contents, inked(painter, next))
        }
      }
    }
  )
  painter.entries
  ->Dict.valuesToArray
  ->Array.forEach(entry =>
    if seen->Dict.get(entry.stroke.id) == None && !(carried->Array.includes(entry.stroke.id)) {
      zone := union(zone.contents, inked(painter, entry))
      leaves(painter, entry)
      extra := extra.contents + 1
    }
  )
  // A new stroke on top, and nothing else: it draws once, with no clear. A
  // paint area goes behind every line, so it needs its zone redrawn.
  switch (top.contents, zone.contents, extra.contents) {
  | (Some(entry), _, 0)
    if !entry.isArea && strokes->Array.at(-1)->Option.mapOr(false, last => last === entry.stroke) => {
      let ctx = Canvas.context(painter.finished, "2d")
      let place = finishedPlace(painter)
      drawsStroke(painter, ctx, place, entry, clampZone(place, toPixels(painter, place, inked(painter, entry))))
    }
  | (_, Some(zone), _) => redrawsZone(painter, zone)
  | _ => ()
  }
}

let cssTransform = (x, y, s) => `translate(${number(x)}px, ${number(y)}px) scale(${number(s)})`

/** Moves the pixels by the view's offset, in whole device pixels, and paints
 * the strips that enter the canvas. */
let shiftsBack = (painter: t, view: Gesture.view) => {
  let rendered = painter.rendered
  let k = rendered.zoom *. painter.ratio
  let dx = Math.round((rendered.x -. view.x) *. k)
  let dy = Math.round((rendered.y -. view.y) *. k)
  if dx != 0. || dy != 0. {
    let ctx = Canvas.context(painter.finished, "2d")
    Canvas.save(ctx)
    Canvas.setTransform(ctx, 1., 0., 0., 1., 0., 0.)
    Canvas.composite(ctx, "copy")
    Canvas.drawImage(ctx, painter.finished, dx, dy)
    Canvas.restore(ctx)
    painter.rendered = {...rendered, x: rendered.x -. dx /. k, y: rendered.y -. dy /. k}
    let all = extentOf(painter, finishedPlace(painter))
    if dx > 0. {
      redrawsZone(painter, {...all, right: all.left +. dx /. k})
    } else if dx < 0. {
      redrawsZone(painter, {...all, left: all.right +. dx /. k})
    }
    if dy > 0. {
      redrawsZone(painter, {...all, bottom: all.top +. dy /. k})
    } else if dy < 0. {
      redrawsZone(painter, {...all, top: all.bottom +. dy /. k})
    }
  }
}

/** The view moved. A pan moves the canvas with a CSS transform and paints
 * nothing until the view comes near the end of the margin: then the pixels
 * shift back. A zoom scales the canvas during the gesture, and redraws at its
 * end. */
let syncsView = (painter: t) => {
  let view = painter.pad.view
  let pinching = switch painter.pad.gesture {
  | Pinching(_) => true
  | _ => false
  }
  let scale = view.zoom /. painter.rendered.zoom
  if scale == 1. || (pinching && Math.abs(scale -. 1.) < panWobble) {
    let far = (rendered: Gesture.view) =>
      Math.abs((rendered.x -. view.x) *. view.zoom) > nearTheEnd *. painter.mx /. painter.ratio ||
        Math.abs((rendered.y -. view.y) *. view.zoom) > nearTheEnd *. painter.my /. painter.ratio
    if far(painter.rendered) {
      shiftsBack(painter, view)
    }
    let rendered = painter.rendered
    let x = (rendered.x -. view.x) *. view.zoom
    let y = (rendered.y -. view.y) *. view.zoom
    Canvas.setStyle(painter.finished, "transform", x == 0. && y == 0. && scale == 1. ? "none" : cssTransform(x, y, scale))
  } else if pinching {
    let rendered = painter.rendered
    Canvas.setStyle(
      painter.finished,
      "transform",
      cssTransform((rendered.x -. view.x) *. view.zoom, (rendered.y -. view.y) *. view.zoom, scale),
    )
  } else {
    redrawsAll(painter)
  }
}

/** A pan or zoom end: the finished canvas shows the true view again. */
let syncsGestureEnd = (painter: t) =>
  switch painter.pad.gesture {
  | Pinching(_) => ()
  | _ if painter.pad.view.zoom != painter.rendered.zoom => redrawsAll(painter)
  | _ => ()
  }

/** The selection leaves the finished canvas when a move starts: its zone
 * redraws without it, and it goes on its own layer, once. */
let startsMove = (painter: t) => {
  let selected = painter.pad.selection
  let place = viewPlace(painter, painter.pad.view)
  Canvas.setStyle(painter.moving, "transform", "none")
  let ctx = Canvas.context(painter.moving, "2d")
  let zone = ref(None)
  let lifted = selected->Array.filterMap(id => painter.entries->Dict.get(id))
  lifted->Array.forEach(entry => {
    zone := union(zone.contents, inked(painter, entry))
    leaves(painter, entry)
  })
  painter.carried = selected
  let wide: Rtree.box = {left: 0., top: 0., right: 1e7, bottom: 1e7}
  lifted->Array.forEach(entry => drawsStroke(painter, ctx, place, entry, wide))
  zone.contents->Option.forEach(zone => redrawsZone(painter, zone))
  // A layer holds one blend: a selection with an opaque stroke keeps normal
  // compositing, so that stroke stays opaque.
  let washes = lifted != [] && lifted->Array.every(entry => opacityOf(painter, entry.stroke) < 1.)
  Canvas.setStyle(painter.moving, "mix-blend-mode", washes ? blend(painter.pad) : "normal")
  Canvas.setStyle(painter.moving, "display", "block")
}

let endsMove = (painter: t) => {
  painter.carried = []
  let ctx = Canvas.context(painter.moving, "2d")
  Canvas.setTransform(ctx, 1., 0., 0., 1., 0., 0.)
  Canvas.clearRect(ctx, 0., 0., painter.width *. painter.ratio, painter.height *. painter.ratio)
  Canvas.setStyle(painter.moving, "transform", "none")
  Canvas.setStyle(painter.moving, "mix-blend-mode", "normal")
  Canvas.setStyle(painter.moving, "display", "none")
}

/** The live group: frozen curves once each, the tail cleared at each move. */
let syncsLive = (painter: t) => {
  let pad = painter.pad
  let tailCtx = Canvas.context(painter.tail, "2d")
  let frozenCtx = Canvas.context(painter.frozen, "2d")
  let clears = (ctx, element: Dom.element) => {
    Canvas.save(ctx)
    Canvas.setTransform(ctx, 1., 0., 0., 1., 0., 0.)
    Canvas.clearRect(ctx, 0., 0., Canvas.getWidth(element)->Int.toFloat, Canvas.getHeight(element)->Int.toFloat)
    Canvas.restore(ctx)
  }
  clears(tailCtx, painter.tail)
  switch pad.live {
  | None =>
    if painter.liveId != "" {
      clears(frozenCtx, painter.frozen)
      painter.liveId = ""
      painter.drawn = 0
      Canvas.setStyle(painter.group, "opacity", "1")
      Canvas.setStyle(painter.group, "mix-blend-mode", "normal")
    }
  | Some(live) => {
      let place = viewPlace(painter, pad.view)
      let color = colorOf(painter, live.ink)
      if live.id != painter.liveId {
        clears(frozenCtx, painter.frozen)
        painter.liveId = live.id
        painter.drawn = 0
        Canvas.setStyle(painter.group, "opacity", opacityOf(painter, live)->Float.toString)
        // A watercolor stroke looks the same before and after the lift: on
        // the finished canvas it is laid with this blend.
        Canvas.setStyle(painter.group, "mix-blend-mode", opacityOf(painter, live) < 1. ? blend(pad) : "normal")
      }
      let width = Pad.widthOf(live, pad.settings)
      let setUp = ctx => {
        Canvas.save(ctx)
        puts(ctx, painter, place)
        Canvas.strokeStyle(ctx, color)
        Canvas.fillStyle(ctx, color)
        Canvas.lineWidth(ctx, width)
        Canvas.lineCap(ctx, "round")
        Canvas.lineJoin(ctx, "round")
      }
      switch live.area {
      | Some(_) => {
          setUp(tailCtx)
          Canvas.fillPath(tailCtx, Canvas.path(Ink.pathOf(Straight(live.raw->Array.copy))))
          Canvas.restore(tailCtx)
        }
      | None => {
          switch live.line {
          | Some(Bezier(curves)) if curves->Array.length > painter.drawn => {
              setUp(frozenCtx)
              for index in painter.drawn to curves->Array.length - 1 {
                Canvas.strokePath(frozenCtx, Canvas.path(Ink.pathOf(Bezier([curves->Array.getUnsafe(index)]))))
              }
              Canvas.restore(frozenCtx)
              painter.drawn = curves->Array.length
            }
          | _ => ()
          }
          let tail = live.raw->Array.slice(~start=pad.tail)
          if tail->Array.length > 0 {
            setUp(tailCtx)
            Canvas.strokePath(tailCtx, Canvas.path(Ink.live(tail)))
            Canvas.restore(tailCtx)
          }
        }
      }
    }
  }
}

let resizes = (painter: t) => {
  let box = painter.host->Browser.rect
  painter.ratio = Canvas.devicePixelRatio()
  painter.width = box.width
  painter.height = box.height
  let w = Math.ceil(box.width *. painter.ratio)
  let h = Math.ceil(box.height *. painter.ratio)
  let part = marginOf(w, h)
  painter.mx = Math.floor(w *. part)
  painter.my = Math.floor(h *. part)
  [painter.frozen, painter.tail, painter.moving]->Array.forEach(one => {
    Canvas.setWidth(one, w->Float.toInt)
    Canvas.setHeight(one, h->Float.toInt)
  })
  let wide = w +. 2. *. painter.mx
  let high = h +. 2. *. painter.my
  [painter.finished, painter.scratch]->Array.forEach(one => {
    Canvas.setWidth(one, wide->Float.toInt)
    Canvas.setHeight(one, high->Float.toInt)
  })
  let css = value => `${number(value /. painter.ratio)}px`
  Canvas.setStyle(painter.finished, "left", css(-.painter.mx))
  Canvas.setStyle(painter.finished, "top", css(-.painter.my))
  Canvas.setStyle(painter.finished, "width", css(wide))
  Canvas.setStyle(painter.finished, "height", css(high))
  Canvas.setStyle(painter.finished, "transform-origin", `${css(painter.mx)} ${css(painter.my)}`)
  redrawsAll(painter)
}

let make = (pad: Pad.t, ~host, ~finished, ~group, ~frozen, ~tail, ~moving): t => {
  let painter = {
    pad,
    host,
    lastStrokes: pad.strokes,
    maxWidth: 1.,
    finished,
    group,
    frozen,
    tail,
    moving,
    scratch: Canvas.createElement("canvas"),
    entries: Dict.make(),
    tree: Rtree.make(),
    rendered: pad.view,
    ratio: 1.,
    width: 0.,
    height: 0.,
    mx: 0.,
    my: 0.,
    carried: [],
    drawn: 0,
    liveId: "",
    text: "#222",
    accent: Ink.accent,
    looks: "",
    stops: [],
  }
  readsTheme(painter)
  painter.looks = looksOf(pad)
  // The strokes the pad already holds.
  pad.strokes->Array.forEach(stroke => ignore(enters(painter, stroke)))
  let syncs = () => {
    let looks = looksOf(pad)
    if looks != painter.looks {
      painter.looks = looks
      readsTheme(painter)
      syncsStrokes(painter)
      painter.lastStrokes = pad.strokes
      redrawsAll(painter)
    } else {
      if pad.dragging && painter.carried == [] {
        startsMove(painter)
      } else if !pad.dragging && painter.carried != [] {
        endsMove(painter)
        syncsStrokes(painter)
        painter.lastStrokes = pad.strokes
      }
      if painter.lastStrokes !== pad.strokes {
        painter.lastStrokes = pad.strokes
        syncsStrokes(painter)
      }
    }
    Canvas.setStyle(
      painter.moving,
      "transform",
      cssTransform(pad.moved.x *. pad.view.zoom, pad.moved.y *. pad.view.zoom, 1.),
    )
    syncsView(painter)
    syncsGestureEnd(painter)
  }
  painter.stops = [
    Tilia.watch(
      () => (pad.strokes, pad.view, pad.theme, pad.settings, pad.dragging, pad.moved, pad.gesture),
      _ => syncs(),
    ),
    Tilia.observe(() => {
      pad.live->Option.forEach(live => ignore(live.raw->Array.length))
      syncsLive(painter)
    }),
    Canvas.resizes(host, () => resizes(painter)),
    // The app may set the page's theme after the pad heard of it.
    Canvas.themeChanges(() => {
      let (text, accent) = (painter.text, painter.accent)
      readsTheme(painter)
      if text != painter.text || accent != painter.accent {
        redrawsAll(painter)
      }
    }),
  ]
  resizes(painter)
  painter
}

let dispose = (painter: t) => painter.stops->Array.forEach(stop => stop())
