open EpureVitest

// Steps for Painting.feature. The view is at the top left corner with zoom
// 1, so screen points and pad points are the same. After each act, the
// finished ink and the live stroke follow the pad, as the painter does.

given("a blank pad", ({step}) => {
  let pad = Fixture.pad(Fixture.host())
  let ribbons = Ribbons.make()
  let live = Ribbons.live()
  let looks: Ribbons.looks = (stroke, ~depth) =>
    Look.make(stroke, ~theme=pad.theme, ~tokens=pad.tokens, ~settings=pad.settings, ~depth)
  let follows = () => {
    ignore(Ribbons.syncs(ribbons, pad.strokes, ~settings=pad.settings, ~looks))
    Ribbons.lives(live, pad.live, ~tail=pad.tail, ~looks)
  }
  let named = Dict.make()
  let draws = text => {
    Fixture.draws(pad, Fixture.points(text))
    follows()
  }
  let drawsNamed = (name, text) => {
    draws(text)
    pad.strokes->Array.at(-1)->Option.forEach(last => named->Dict.set(name, last.id))
  }
  let idOf = name => named->Dict.get(name)->Option.getOrThrow(~message=`no stroke ${name}`)
  let nameOf = id =>
    named->Dict.toArray->Array.find(((_, one)) => one == id)->Option.mapOr(id, ((name, _)) => name)
  let point = (x, y): Gesture.spot => {x, y}
  // The color of the first vertex of the finished lines.
  let firstColor = () => {
    let byte = k => TypedArray.get(ribbons.lines.b, 28 + k)->Option.getOr(0)
    (byte(0), byte(1), byte(2), byte(3))
  }

  step("I set the width to {number}", width => pad.sets({...pad.settings, width}))
  step("the theme is dark", () => pad.theme = "dark")
  step("the brush is watercolor", () => {
    pad.sets({...pad.settings, design: "compass"})
    pad.picked = Some({color: {l: 0.6, c: 0.2, h: 320.}, cell: None, wash: true})
  })

  step("the pen taps ({number},{number})", (x, y) => {
    Fixture.draws(pad, [{x, y, p: 1.}])
    follows()
  })
  step("the pen draws through {string}", draws)
  step("the pen drew a stroke {string} through {string}", drawsNamed)
  step("the pen draws a stroke {string} through {string}", drawsNamed)
  step("the pen draws a circle of radius {number} around ({number},{number})", (r, cx, cy) => {
    Fixture.draws(
      pad,
      Array.fromInitializer(~length=361, index => {
        let angle = Int.toFloat(index) *. Math.Constants.pi /. 180.
        ({x: cx +. r *. Math.cos(angle), y: cy +. r *. Math.sin(angle), p: 1.}: Ink.point)
      }),
    )
    follows()
  })
  step("the pen goes down at ({number},{number}) and moves to ({number},{number})", (x0, y0, x1, y1) => {
    let at = (x, y) => Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x, ~y)
    pad.takes(Down(at(x0, y0)))
    for index in 1 to 20 {
      let t = Int.toFloat(index) /. 20.
      pad.takes(Move(at(x0 +. (x1 -. x0) *. t, y0 +. (y1 -. y0) *. t)))
    }
    follows()
  })
  let paints = text => {
    pad.tool = "paint"
    draws(text)
    pad.tool = "ink"
  }
  step("the paint tool draws through {string}", paints)
  step("the paint tool drew through {string}", paints)
  step("the eraser goes from ({number},{number}) to ({number},{number})", (x0, y0, x1, y1) => {
    pad.tool = "eraser"
    Fixture.draws(
      pad,
      Array.fromInitializer(~length=101, index => {
        let t = Int.toFloat(index) /. 100.
        ({x: x0 +. (x1 -. x0) *. t, y: y0 +. (y1 -. y0) *. t, p: 1.}: Ink.point)
      }),
    )
    pad.tool = "ink"
    follows()
  })
  step("one finger circled through {string}", text => {
    Fixture.traces(pad, Fixture.points(text))
    follows()
  })
  step("I delete the selection", () => {
    pad.deletes()
    follows()
  })
  step("one finger drags from ({number},{number}) to ({number},{number}) and stays down", (x0, y0, x1, y1) => {
    let id = Fixture.finger()
    let at = (x, y) => Fixture.pointer(~id, ~kind=Touch, ~x, ~y)
    pad.takes(Down(at(x0, y0)))
    [0.25, 0.5, 0.75, 1.]->Array.forEach(t => pad.takes(Move(at(x0 +. (x1 -. x0) *. t, y0 +. (y1 -. y0) *. t))))
    follows()
  })

  step("the ribbon covers ({number},{number})", (x, y) =>
    expect(Ribbons.covers(ribbons, point(x, y))).toBe(true)
  )
  step("the ribbon does not cover ({number},{number})", (x, y) =>
    expect(Ribbons.covers(ribbons, point(x, y))).toBe(false)
  )
  step("the live ribbon covers ({number},{number})", (x, y) =>
    expect(Ribbons.liveCovers(live, point(x, y))).toBe(true)
  )
  step("the middle of the ribbon is within {number} of the stroke's curves", most => {
    let line = pad.strokes->Array.at(-1)->Option.getOrThrow->Pad.lineOf(pad.settings)
    let middle = Ribbon.pointsOf(line)
    let curves = switch line {
    | Bezier(curves) => curves
    | _ => []
    }
    let distance = (p: Gesture.spot, a: Gesture.spot, b: Gesture.spot) => {
      let dx = b.x -. a.x
      let dy = b.y -. a.y
      let length = dx *. dx +. dy *. dy
      let t = length == 0. ? 0. : Math.max(0., Math.min(1., ((p.x -. a.x) *. dx +. (p.y -. a.y) *. dy) /. length))
      Math.hypot(p.x -. a.x -. t *. dx, p.y -. a.y -. t *. dy)
    }
    let farthest = curves->Array.reduce(0., (most, curve) =>
      Array.fromInitializer(~length=33, index => Ink.bezier(curve, Int.toFloat(index) /. 32.))->Array.reduce(
        most,
        (most, on) => {
          let p = point(on.x, on.y)
          let nearest = ref(Float.Constants.positiveInfinity)
          for index in 0 to middle->Array.length - 2 {
            nearest :=
              Math.min(nearest.contents, distance(p, middle->Array.getUnsafe(index), middle->Array.getUnsafe(index + 1)))
          }
          Math.max(most, nearest.contents)
        },
      )
    )
    expect(curves->Array.length > 0).toBe(true)
    expect(farthest <= most +. 1e-9).toBe(true)
  })
  step("the stroke {string} is nearer than the stroke {string}", (near, far) => {
    let depth = name => Ribbons.depthOf(ribbons.places->Dict.get(idOf(name))->Option.getOrThrow)
    expect(depth(near) < depth(far)).toBe(true)
  })
  step("the buffer was not built again", () => expect(ribbons.builds).toBe(0))
  step("the buffer was built again with {number} stroke", count => {
    expect(ribbons.builds > 0).toBe(true)
    expect(Int.toFloat(ribbons.known->Array.length)).toBe(count)
  })
  step("the frame draws {string}, then {string} moved by ({number},{number})", (still, moved, dx, dy) => {
    let (stays, moves) = Ribbons.parts(ribbons, ~moving=pad.hand == Moving ? pad.selection : [])
    let names = ranges => ranges->Array.flatMap(range => Ribbons.idsIn(ribbons, range))->Array.map(nameOf)->Array.join(" ")
    expect(names(stays)).toBe(still)
    expect(names(moves)).toBe(moved)
    expect((pad.moved.x, pad.moved.y)).toEqual((dx, dy))
  })
  step("the ribbon has the dark theme's text color", () => {
    let (_, dark) = Ink.text
    let color = Ribbon.colorOf(Ink.opaque(dark), 1.)
    let (r, g, b, _) = firstColor()
    expect((r, g, b)).toEqual((color.r, color.g, color.b))
  })
  step("the ribbon's opacity is {number}", opacity => {
    let (_, _, _, a) = firstColor()
    expect(Math.abs(Int.toFloat(a) /. 255. -. opacity) < 0.01).toBe(true)
  })
})
