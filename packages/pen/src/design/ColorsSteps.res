open EpureVitest

@module("react-dom/server")
external renderToStaticMarkup: React.element => string = "renderToStaticMarkup"

// Steps for Colors.feature. The view is at the top left corner with zoom
// 1, so screen points and pad points are the same. A tap on a dot is the
// pad's `chooses`, and a pick in the color picker its `recolors`. The host
// keeps the settings as JSON, and records each change it hears.

given("a blank pad", ({step}) => {
  let host = Fixture.host()
  let pad = ref(Fixture.pad(host))
  let named = Dict.make()
  let stroke = name =>
    switch named
    ->Dict.get(name)
    ->Option.flatMap(id => pad.contents.strokes->Array.find(one => one.Pad.id == id)) {
    | Some(one) => one
    | None => JsError.throwWithMessage(`no stroke ${name}`)
    }
  let last = () =>
    switch pad.contents.strokes->Array.at(-1) {
    | Some(one) => one
    | None => JsError.throwWithMessage("the pad has no stroke")
    }
  let read = ref(None)
  // The host gives the pad these settings: the pad is made again from
  // them, and the host has heard nothing yet.
  let gives = (json: JSON.t) => {
    host.saved = Some(json)
    host.heard->Array.splice(~start=0, ~remove=host.heard->Array.length, ~insert=[])
    pad := Fixture.pad(host)
  }
  let heard = () =>
    switch host.heard->Array.at(-1) {
    | Some(json) => Pad.read(json)
    | None => JsError.throwWithMessage("the host heard no change")
    }
  let slots = () =>
    Array.fromInitializer(~length=Ink.slots, slot =>
      Ink.paint(pad.contents.settings, slot)
    )->Array.join(" ")

  step("the pen draws through {string}", text => Fixture.draws(pad.contents, Fixture.points(text)))
  step("the pen drew through {string}", text => Fixture.draws(pad.contents, Fixture.points(text)))
  step("the pen drew a stroke {string} through {string}", (name, text) => {
    Fixture.draws(pad.contents, Fixture.points(text))
    pad.contents.strokes->Array.at(-1)->Option.forEach(one => named->Dict.set(name, one.id))
  })
  step("one finger tapped ({number},{number})", (x, y) => Fixture.taps(pad.contents, x, y))
  step("one finger taps ({number},{number})", (x, y) => Fixture.taps(pad.contents, x, y))
  step("one finger holds still at ({number},{number})", (x, y) =>
    Fixture.holds(pad.contents, x, y, ~lifts=false)
  )
  step("one finger holds still at ({number},{number}) and lifts", (x, y) =>
    Fixture.holds(pad.contents, x, y, ~lifts=true)
  )
  step("one finger held still at ({number},{number})", (x, y) =>
    Fixture.holds(pad.contents, x, y, ~lifts=true)
  )
  step(
    "one finger moves from ({number},{number}) to ({number},{number}) and stays down for half a second",
    (x0, y0, x1, y1) => Fixture.movesThenHeld(pad.contents, (x0, y0), (x1, y1)),
  )
  step("the dot {number} was chosen", slot => pad.contents.chooses(slot))
  step("I tap the dot {number}", slot => pad.contents.chooses(slot))
  step("I pick {string} for the slot {number}", (color, slot) => pad.contents.recolors(slot, color))
  step("I set the width to {number}", width =>
    pad.contents.sets({...pad.contents.settings, width})
  )

  step("the host's free colors are {string}", text =>
    gives(Pad.json({"colors": text->String.split(" ")}))
  )
  step("the host's settings hold no colors", () => gives(Pad.json({"smoothing": 0.05})))
  step("the host's settings hold the colors {string}", text => gives(Pad.json({"colors": text})))
  step("a stroke saved without a color", () =>
    read :=
      Some((JSON.parseOrThrow(`{"id":"1","raw":[{"x":0,"y":0,"p":1}]}`)->Pad.cast: Pad.stroke))
  )
  step("a stroke saved with the color {number}", (color: int) =>
    read :=
      Some(
        (
          JSON.parseOrThrow(
            `{"id":"1","raw":[{"x":0,"y":0,"p":1}],"color":${color->Int.toString}}`,
          )->Pad.cast: Pad.stroke
        ),
      )
  )

  step("the slots paint {string}", text => expect(slots()).toBe(text))
  step("the slot {number} paints {string}", (slot, color) =>
    expect(Ink.paint(pad.contents.settings, slot)).toBe(color)
  )
  step("the slot {number} prints {string}", (slot, color) =>
    expect(Ink.printed(pad.contents.settings, slot)).toBe(color)
  )
  step("the last stroke is in slot {number}", (slot: int) => expect(Pad.slot(last())).toBe(slot))
  step("the last stroke paints {string}", color =>
    expect(Ink.paint(pad.contents.settings, Pad.slot(last()))).toBe(color)
  )
  step("the stroke {string} is in slot {number}", (name, slot: int) =>
    expect(Pad.slot(stroke(name))).toBe(slot)
  )
  step("the current slot is {number}", (slot: int) => expect(pad.contents.color).toBe(slot))
  step("the circle is around ({number},{number})", (x, y) =>
    expect(pad.contents.ring).toEqual(Some({Gesture.x, y}))
  )
  step("nothing is selected", () => expect(pad.contents.selection).toEqual([]))
  step("the stroke {string} is selected", name =>
    expect(pad.contents.selection->Array.includes(stroke(name).id)).toBe(true)
  )
  step("the host heard the slot {number} paint {string}", (slot, color) =>
    expect(Ink.paint(heard(), slot)).toBe(color)
  )
  step("the host heard the width {number}", width => expect(heard().width).toBe(width))
  step("the host heard no change", () => expect(host.heard->Array.length).toBe(0))
  let markup = () => renderToStaticMarkup(<ScribbleView pad=pad.contents />)
  let count = (text, part) => text->String.split(part)->Array.length - 1
  step("the pad shows {number} dots", (dots: int) => {
    let text = markup()
    expect(count(text, `class="dot"`) + count(text, `class="dot on"`)).toBe(dots)
  })
  step("the dot {number} is ringed", (slot: int) => {
    let text = markup()
    expect((
      count(text, `class="dot on"`),
      text->String.includes(`aria-label="color ${slot->Int.toString}" class="dot on"`),
    )).toEqual((1, true))
  })
  step("the pad draws a stroke painted {string}", color =>
    expect(markup()->String.includes(`class="ink ink--line" style="--pen-color:${color}"`)).toBe(
      true,
    )
  )
  step("that stroke is in slot {number}", (slot: int) =>
    expect(read.contents->Option.map(Pad.slot)).toEqual(Some(slot))
  )
})
