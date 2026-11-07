open EpureVitest

@module("react-dom/server")
external renderToStaticMarkup: React.element => string = "renderToStaticMarkup"

// Steps for Colors.feature. The view is at the top left corner with zoom
// 1, so screen points and pad points are the same. A tap on a dot is the
// pad's `chooses`, and a pick in the color picker its `recolors`.

given("a blank pad", ({step}) => {
  let storage = Fixture.storage()
  let pad = ref(Pad.make(~storage))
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
  // Saved settings, then the pad reloads them.
  let saves = text => {
    storage.write(Pad.key, text)
    pad := Pad.make(~storage)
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
  step("the dot {number} was tapped", slot => pad.contents.chooses(slot))
  step("I tap the dot {number}", slot => pad.contents.chooses(slot))
  step("I pick {string} for the slot {number}", (color, slot) => pad.contents.recolors(slot, color))
  step("the pad reloads", () => pad := Pad.make(~storage))

  step("the saved free colors are {string}", text =>
    saves(JSON.stringify(Pad.json({"settings": {"colors": text->String.split(" ")}})))
  )
  step("the settings were saved without colors", () => saves(`{"settings":{"smoothing":0.05}}`))
  step("the settings were saved with the colors {string}", text =>
    saves(JSON.stringify(Pad.json({"settings": {"colors": text}})))
  )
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
