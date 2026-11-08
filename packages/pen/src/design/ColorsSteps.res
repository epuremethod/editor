open EpureVitest

// Steps for Colors.feature. The view is at the top left corner with zoom 1,
// so screen points and pad points are the same. The host keeps the settings
// as JSON, and records each change it hears.

given("a blank pad", ({step}) => {
  let host = Fixture.host()
  let pad = ref(Fixture.pad(host))
  let last = () =>
    switch pad.contents.strokes->Array.at(-1) {
    | Some(one) => one
    | None => JsError.throwWithMessage("the pad has no stroke")
    }
  // The host gives the pad these settings: the pad is made again from
  // them, and the host has heard nothing yet.
  let gives = (json: JSON.t) => {
    host.saved = Some(json)
    host.heard->Array.splice(~start=0, ~remove=host.heard->Array.length, ~insert=[])
    pad := Fixture.pad(host)
  }

  step("the pen draws through {string}", text => Fixture.draws(pad.contents, Fixture.points(text)))
  step("the pen holds still at ({number},{number})", (x, y) =>
    Fixture.penHolds(pad.contents, x, y, ~lifts=false)
  )
  step("the pen holds still at ({number},{number}) and lifts", (x, y) =>
    Fixture.penHolds(pad.contents, x, y, ~lifts=true)
  )
  step("the pen held still at ({number},{number})", (x, y) =>
    Fixture.penHolds(pad.contents, x, y, ~lifts=false)
  )
  step(
    "the pen moves from ({number},{number}) to ({number},{number}) and stays down for a third of a second",
    (x0, y0, x1, y1) => Fixture.penMovesThenHeld(pad.contents, (x0, y0), (x1, y1)),
  )
  step("one finger holds still at ({number},{number})", (x, y) =>
    Fixture.holds(pad.contents, x, y, ~lifts=false)
  )
  step("I set the width to {number}", width =>
    pad.contents.sets({...pad.contents.settings, width})
  )
  step("the host's free colors are {string}", text =>
    gives(Pad.json({"colors": text->String.split(" ")}))
  )
  step("the host's settings hold no colors", () => gives(Pad.json({"smoothing": 0.05})))
  step("the host's settings hold the colors {string}", text => gives(Pad.json({"colors": text})))

  step("the last stroke is in lane {number}", (lane: int) =>
    expect(
      switch last().ink {
      | Some(Lane({lane})) => lane
      | _ => -1
      },
    ).toBe(lane)
  )
  step("the pad shows no rings", () => expect(pad.contents.menu == None).toBe(true))
  step("the rings are around ({number},{number})", (x, y) =>
    expect(pad.contents.menu->Option.map(menu => (menu.center.x, menu.center.y))).toEqual(Some((x, y)))
  )
  step("the pad has no stroke", () => expect(pad.contents.strokes->Array.length).toBe(0))
  step("the host heard the width {number}", width =>
    expect(host.heard->Array.at(-1)->Option.map(json => Pad.read(json).width)).toEqual(Some(width))
  )
  step("the free colors read {string}", text =>
    expect(pad.contents.settings.colors->Array.join(" ")).toBe(text)
  )
})
