open EpureVitest

// Steps for Gestures.feature. Points in parentheses are screen points;
// quoted point lists are pad points. The background's view is at the top
// left corner with zoom 1, so a stroke drawn there is in pad points too.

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

  step("the view is at ({number},{number}) with zoom {number}", (x, y, zoom) =>
    pad.view = {x, y, zoom}
  )

  step("one finger taps ({number},{number})", (x, y) => Fixture.taps(pad, x, y))
  step("one finger tapped ({number},{number})", (x, y) => Fixture.taps(pad, x, y))
  step("one finger drags from ({number},{number}) to ({number},{number})", (x0, y0, x1, y1) =>
    Fixture.drags(pad, (x0, y0), (x1, y1))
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
  step("the pen draws {number} dashes in a row, each with a new pointer", (count: int) =>
    for index in 1 to count {
      let id = pens.contents + index
      let y = 300. +. Int.toFloat(index) *. 30.
      pad.takes(Down(Fixture.pointer(~id, ~kind=Pen, ~x=300., ~y)))
      pad.takes(Move(Fixture.pointer(~id, ~kind=Pen, ~x=310., ~y)))
      pad.takes(Up(Fixture.pointer(~id, ~kind=Pen, ~x=320., ~y)))
    }
  )

  step("the stroke {string} is selected", name =>
    expect(pad.selection->Array.includes(stroke(name).id)).toBe(true)
  )
  step("the selection is {string}", names =>
    expect(pad.selection->Array.map(nameOf)->Array.join(" ")).toBe(names)
  )
  step("nothing is selected", () => expect(pad.selection).toEqual([]))
  step("the stroke {string} goes through {string}", (name, text) =>
    expect(stroke(name).raw->Fixture.written).toBe(Fixture.points(text)->Fixture.written)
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
