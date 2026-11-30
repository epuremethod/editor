open EpureVitest

// Steps for Gestures.feature. Points in parentheses are screen points;
// quoted point lists are pad points. The background's view is at the top
// left corner with zoom 1, so a stroke drawn there is in pad points too.

// tilia answers its meta key only through a proxy it made.
let wraps: 'a => bool = %raw(`value => value != null && value[Symbol.for('tilia:metaKey')] !== undefined`)

given("a blank pad", ({step}) => {
  let pad = Pad.make()
  let named = Dict.make()
  let stroke = name =>
    switch named->Dict.get(name)->Option.flatMap(id => pad.strokes->Array.find(one => one.Pad.id == id)) {
    | Some(one) => one
    | None => JsError.throwWithMessage(`no stroke ${name}`)
    }
  let nameOf = id =>
    named
    ->Dict.toArray
    ->Array.find(((_, one)) => one == id)
    ->Option.mapOr(id, ((name, _)) => name)
  let pen = ref(None)

  step("the pen drew a stroke {string} through {string}", (name, text) => {
    // Pad points: drawn at the top left corner with zoom 1.
    let view = pad.view
    pad.view = Pad.origin
    Fixture.draws(pad, Fixture.points(text))
    pad.view = view
    pad.strokes->Array.at(-1)->Option.forEach(last => named->Dict.set(name, last.id))
  })
  step("the pen drew a stroke {string} with the width {number} through {string}", (name, width, text) => {
    let settings = pad.settings
    pad.sets({...settings, width})
    let view = pad.view
    pad.view = Pad.origin
    Fixture.draws(pad, Fixture.points(text))
    pad.view = view
    pad.sets(settings)
    pad.strokes->Array.at(-1)->Option.forEach(last => named->Dict.set(name, last.id))
  })
  step("the stroke {string} is set to the width {number}", (name, width) => {
    let id = stroke(name).id
    pad.loads(pad.strokes->Array.map(one => one.id == id ? {...one, width} : one))
  })

  step("the view is at ({number},{number}) with zoom {number}", (x, y, zoom) =>
    pad.view = {x, y, zoom}
  )

  step("one finger taps ({number},{number})", (x, y) => Fixture.taps(pad, x, y))
  step("one finger tapped ({number},{number})", (x, y) => Fixture.taps(pad, x, y))
  let dragged = ref(0.)
  let before = ref(pad.strokes)
  step("one finger drags from ({number},{number}) to ({number},{number})", (x0, y0, x1, y1) => {
    before := pad.strokes
    let start = Date.now()
    Fixture.drags(pad, (x0, y0), (x1, y1))
    dragged := Date.now() -. start
  })
  step("the drag took less than {number} ms", most =>
    if dragged.contents >= most {
      JsError.throwWithMessage(`the drag took ${dragged.contents->Float.toString} ms`)
    }
  )
  step("{number} strokes moved by ({number},{number})", (count, dx, dy) => {
    let moved =
      pad.strokes
      ->Array.filter(stroke =>
        before.contents
        ->Array.find(one => one.Pad.id == stroke.id)
        ->Option.mapOr(false, (one: Pad.stroke) =>
          switch (one.raw[0], stroke.raw[0]) {
          | (Some(a), Some(b)) => b.x -. a.x == dx && b.y -. a.y == dy
          | _ => false
          }
        )
      )
      ->Array.length
    if Int.toFloat(moved) != count {
      JsError.throwWithMessage(`${moved->Int.toString} strokes moved`)
    }
  })
  // Short strokes, row on row: the first ones close together at a point,
  // the others in rows far below.
  step(
    "the pad holds {number} more strokes, {number} of them in rows at ({number},{number})",
    (count, grouped, x, y) => {
      let more = Array.fromInitializer(~length=count->Float.toInt, index => {
        let column = Int.toFloat(mod(index, 40)) *. 22.
        let row = Int.toFloat(index / 40)
        let top = Int.toFloat(index) < grouped ? y +. row *. 12. : y +. 1000. +. row *. 60.
        let raw: array<Ink.point> = [{x: x +. column, y: top, p: 1.}, {x: x +. column +. 20., y: top +. 10., p: 1.}]
        ({id: `more${index->Int.toString}`, raw, line: Straight(raw)}: Pad.stroke)
      })
      pad.loads([...pad.strokes, ...more])
    },
  )
  step("one finger circles through {string}", text => Fixture.traces(pad, Fixture.points(text)))
  step("one finger circled through {string}", text => Fixture.traces(pad, Fixture.points(text)))
  step("one finger circles through {string} without lifting", text =>
    Fixture.traces(pad, Fixture.points(text), ~lifts=false)
  )
  step("one finger moves through {string}", text => Fixture.traces(pad, Fixture.points(text)))
  step("one finger flicks from ({number},{number}) to ({number},{number}) in {number} ms", (x0, y0, x1, y1, ms) =>
    Fixture.flicks(pad, (x0, y0), (x1, y1), ~ms)
  )
  step("one finger flicked from ({number},{number}) to ({number},{number}) in {number} ms", (x0, y0, x1, y1, ms) =>
    Fixture.flicks(pad, (x0, y0), (x1, y1), ~ms)
  )
  step(
    "one finger flicks from ({number},{number}) to ({number},{number}) in {number} ms and rests {number} ms before the lift",
    (x0, y0, x1, y1, ms, rest) => Fixture.flicks(pad, (x0, y0), (x1, y1), ~ms, ~rest),
  )
  let touched = ref(pad.view)
  step("one finger touches ({number},{number})", (x, y) => {
    pad.takes(Down(Fixture.pointer(~id=Fixture.finger(), ~kind=Touch, ~x, ~y)))
    touched := pad.view
  })
  step("{number} second(s) passes", seconds => Fixture.waits(pad, seconds *. 1000.))
  step("the glide ends", () => Fixture.glidesToEnd(pad))
  step("I delete the selection", () => pad.deletes())
  step("tilia wraps no stroke and no stroke's points", () => {
    let wrapped = pad.strokes->Array.filter(stroke => wraps(stroke) || wraps(stroke.raw))->Array.length
    if wrapped > 0 {
      JsError.throwWithMessage(`tilia wraps ${wrapped->Int.toString} strokes`)
    }
  })
  step("the pane is {number} by {number} px", (width, height) => pad.pane = {width, height})
  step("a left hand", () => pad.sets({...pad.settings, hand: "left"}))
  step("the delete cross is at ({number},{number})", (x, y) =>
    switch pad.crossAt {
    | Some(at) if at.x == x && at.y == y => ()
    | Some(at) =>
      JsError.throwWithMessage(`the delete cross is at (${at.x->Float.toString},${at.y->Float.toString})`)
    | None => JsError.throwWithMessage("there is no delete cross")
    }
  )

  step("two fingers move together by ({number},{number})", (dx, dy) =>
    Fixture.pinches(pad, (300., 300.), (400., 300.), (300. +. dx, 300. +. dy), (400. +. dx, 300. +. dy))
  )
  step("two fingers spread from {number} apart to {number} apart around ({number},{number})", (d0, d1, x, y) =>
    Fixture.pinches(pad, (x -. d0 /. 2., y), (x +. d0 /. 2., y), (x -. d1 /. 2., y), (x +. d1 /. 2., y))
  )
  step("two fingers pinch from {number} apart to {number} apart around ({number},{number})", (d0, d1, x, y) =>
    Fixture.pinches(pad, (x -. d0 /. 2., y), (x +. d0 /. 2., y), (x -. d1 /. 2., y), (x +. d1 /. 2., y))
  )

  step("the pen draws on the screen through ({number},{number}) and ({number},{number})", (x0, y0, x1, y1) =>
    Fixture.draws(pad, [{x: x0, y: y0, p: 1.}, {x: x1, y: y1, p: 1.}])
  )
  step("the pen starts a stroke at ({number},{number})", (x, y) => {
    let at = Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x, ~y)
    pen := Some(at)
    pad.takes(Down(at))
  })
  // Safari gives each touch of the pen its own pointer id.
  let pens = ref(Fixture.pen)
  let first = ref(Fixture.pen)
  step("the pen touches again at ({number},{number}) before the first stroke's up", (x, y) => {
    first := pens.contents
    pens := pens.contents + 100
    pad.takes(Down(Fixture.pointer(~id=pens.contents, ~kind=Pen, ~x, ~y)))
  })
  step("the first stroke's up comes now", () =>
    pad.takes(Up(Fixture.pointer(~id=first.contents, ~kind=Pen, ~x=0., ~y=0.)))
  )
  step("the pen ends the stroke at ({number},{number})", (x, y) => {
    let at = Fixture.pointer(~id=pens.contents, ~kind=Pen, ~x, ~y)
    pad.takes(Move(at))
    pad.takes(Up(at))
  })
  step("Safari cancels the pen at ({number},{number})", (x, y) => {
    let at = Fixture.pointer(~id=pens.contents, ~kind=Pen, ~x, ~y)
    pad.takes(Move(at))
    pad.takes(Cancel(at))
  })
  // A contact that Safari gives with no pointerdown has a pointer id of its own.
  let lost = 900
  step("a contact of the pen moves with pressure through {string}, with no down", text =>
    Fixture.points(text)->Array.forEach(point =>
      pad.takes(Move(Fixture.pointer(~id=lost, ~kind=Pen, ~x=point.x, ~y=point.y)))
    )
  )
  let hovers = (x, y) => pad.takes(Move(Fixture.pointer(~id=lost, ~kind=Pen, ~x, ~y, ~pressure=0.)))
  step("a contact of the pen moves with no pressure to ({number},{number})", hovers)
  step("that contact moves with no pressure to ({number},{number})", hovers)
  step("that contact lifts at ({number},{number})", (x, y) =>
    pad.takes(Up(Fixture.pointer(~id=lost, ~kind=Pen, ~x, ~y)))
  )
  step("the pen draws {number} dashes in a row, each with a new pointer", (count: int) =>
    for index in 1 to count {
      let id = pens.contents + index
      let y = 300. +. Int.toFloat(index) *. 30.
      pad.takes(Down(Fixture.pointer(~id, ~kind=Pen, ~x=300., ~y)))
      pad.takes(Move(Fixture.pointer(~id, ~kind=Pen, ~x=310., ~y)))
      pad.takes(Up(Fixture.pointer(~id, ~kind=Pen, ~x=320., ~y)))
    }
  )

  // The hover runs along a line, with a clock.
  let clock = ref(1000.)
  let along = ref(300.)
  let hoversOn = (~mouse=false, ms, px) => {
    clock := clock.contents +. ms
    along := along.contents +. px
    let at = Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=along.contents, ~y=500., ~pressure=0., ~t=clock.contents)
    pad.takes(Move({...at, mouse}))
  }
  let pauses = (~mouse=false, count, ms, px) => {
    hoversOn(~mouse, 8., 1.)
    for _ in 1 to count {
      hoversOn(~mouse, ms, px)
    }
  }
  step("the hover of the pen pauses {number} times, each time {number} ms long and {number} px away", (
    count: int,
    ms,
    px,
  ) => pauses(count, ms, px))
  step("the hover of the pen paused {number} times, each time {number} ms long and {number} px away", (
    count: int,
    ms,
    px,
  ) => pauses(count, ms, px))
  step("a mouse with no button pauses {number} times, each time {number} ms long and {number} px away", (
    count: int,
    ms,
    px,
  ) => pauses(~mouse=true, count, ms, px))
  step("the pen hovers for {number} second, {number} px every {number} ms", (seconds, px, ms) =>
    for _ in 1 to Float.toInt(seconds *. 1000. /. ms) {
      hoversOn(ms, px)
    }
  )
  step("the pen taps the grip of the tray", () => {
    let at: Tray.pointer = {id: Fixture.pen, kind: Pen, x: 0., y: 0., t: clock.contents}
    pad.trays(Down(at, Grip))
    pad.trays(Up(at))
  })
  step("the touches are frozen", () => expect(pad.touchesFrozen).toBe(true))
  step("the touches are not frozen", () => expect(pad.touchesFrozen).toBe(false))

  step("the stroke {string} is selected", name =>
    expect(pad.selection->Array.includes(stroke(name).id)).toBe(true)
  )
  step("the selection is {string}", names =>
    expect(pad.selection->Array.map(nameOf)->Array.join(" ")).toBe(names)
  )
  step("nothing is selected", () => expect(pad.selection).toEqual([]))
  step("the tray shows", () => expect(pad.trayHidden).toBe(false))
  step("the tray is shown", () => pad.trayHidden = false)
  step("the stroke {string} goes through {string}", (name, text) =>
    expect(stroke(name).raw->Fixture.written).toBe(Fixture.points(text)->Fixture.written)
  )
  step("the stroke {string} has the width {number}", (name, width) =>
    expect(Pad.widthOf(stroke(name), pad.settings)).toBeCloseTo(width, ~digits=3)
  )
  step("the pad has {number} stroke(s)", (count: int) => expect(pad.strokes->Array.length).toBe(count))
  step("the last stroke keeps the raw points {string}", text =>
    expect(pad.strokes->Array.at(-1)->Option.map(one => one.raw->Fixture.written)).toEqual(
      Some(Fixture.points(text)->Fixture.written),
    )
  )
  step("the view has scrolled more than {number}", least => expect(pad.view.y).toBeGreaterThan(least))
  step("the view's top is above {number}", top => expect(pad.view.y).toBeLessThan(top))
  step("the view has not moved since the touch", () => expect(pad.view).toEqual(touched.contents))
  step("the view shows ({number},{number}) at zoom {number}", (x, y, zoom) =>
    expect((pad.view.x, pad.view.y, pad.view.zoom)).toEqual((x, y, zoom))
  )
})
