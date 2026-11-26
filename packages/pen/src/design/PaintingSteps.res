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
    pad.live->Option.forEach(live => ribbons.fresh->Set.add(live.id))
    ignore(Ribbons.syncs(ribbons, pad.strokes, ~settings=pad.settings, ~looks))
    Ribbons.lives(live, pad.live, ~tail=pad.tail, ~looks, ~normal=pad.settings.normal, ~seed=pad.strokes->Array.length)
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
  step("the host lays a backdrop", () => pad.lays(Some({paper: "white", tiles: [], kept: []})))
  step("the host turns the glaze on", () => pad.glaze = true)
  step("the ink is laid once and multiplies the page", () => expect(Pad.glazes(pad)).toEqual(Some(Effect.Multiply)))
  step("the ink is laid once and screens the page", () => expect(Pad.glazes(pad)).toEqual(Some(Effect.Screen)))
  step("the ink is drawn straight on the canvas", () => expect(Pad.glazes(pad)).toEqual(None))
  step("the host loads a watercolor stroke through {string}", text => {
    pad.loads([{id: "1", order: 16, raw: Fixture.points(text), brush: Brush.watercolor}])
    follows()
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
  let goes = (x0, y0, p0, x1, y1, p1) => {
    let at = (x, y, pressure) => Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x, ~y, ~pressure)
    pad.takes(Down(at(x0, y0, p0)))
    for index in 1 to 20 {
      let t = Int.toFloat(index) /. 20.
      pad.takes(Move(at(x0 +. (x1 -. x0) *. t, y0 +. (y1 -. y0) *. t, p0 +. (p1 -. p0) *. t)))
    }
    follows()
  }
  step("the pen goes down at ({number},{number}) and moves to ({number},{number})", (x0, y0, x1, y1) =>
    goes(x0, y0, 1., x1, y1, 1.)
  )
  step(
    "the pen goes down at ({number},{number}) at pressure {number} and moves to ({number},{number}) at pressure {number}",
    goes,
  )
  step("I turn the pressure on", () => pad.sets({...pad.settings, pressure: true}))
  step("I set the normal pressure to {number}", normal => {
    pad.sets({...pad.settings, normal})
    follows()
  })
  step("the pen draws through ({number},{number}) at pressure {number} and ({number},{number}) at pressure {number}", (
    x0,
    y0,
    p0,
    x1,
    y1,
    p1,
  ) => {
    Fixture.draws(pad, [{x: x0, y: y0, p: p0}, {x: x1, y: y1, p: p1}])
    follows()
  })
  let paints = text => {
    pad.sets({...pad.settings, tool: "paint"})
    draws(text)
    pad.sets({...pad.settings, tool: "ink"})
  }
  step("the paint tool draws through {string}", paints)
  step("the paint tool drew through {string}", paints)
  step("the eraser goes from ({number},{number}) to ({number},{number})", (x0, y0, x1, y1) => {
    pad.sets({...pad.settings, tool: "eraser"})
    Fixture.draws(
      pad,
      Array.fromInitializer(~length=101, index => {
        let t = Int.toFloat(index) /. 100.
        ({x: x0 +. (x1 -. x0) *. t, y: y0 +. (y1 -. y0) *. t, p: 1.}: Ink.point)
      }),
    )
    pad.sets({...pad.settings, tool: "ink"})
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

  step("the pen writes through {string} from {number} s to {number} s", (text, from, until) => {
    let points = Fixture.points(text)
    let a = points->Array.getUnsafe(0)
    let b = points->Array.at(-1)->Option.getOrThrow
    let at = k => {
      let k = Int.toFloat(k) /. 20.
      Fixture.pointer(
        ~id=Fixture.pen,
        ~kind=Pen,
        ~x=a.x +. (b.x -. a.x) *. k,
        ~y=a.y +. (b.y -. a.y) *. k,
        ~t=(from +. (until -. from) *. k) *. 1000.,
      )
    }
    pad.takes(Down(at(0)))
    follows()
    for k in 1 to 20 {
      pad.takes(Move(at(k)))
    }
    pad.takes(Up(at(20)))
    follows()
  })
  step("the pad loads a stroke through {string} written at {number} s", (text, time) => {
    let raw = Fixture.points(text)->Array.map(point => {...point, t: time *. 1000.})
    pad.loads([{id: "loaded", raw, line: Straight(raw)}])
    follows()
  })
  // The vertices whose center is the point.
  let floatOf = (vertex, k) =>
    TypedArray.get(ribbons.lines.f, vertex * Ribbon.floats + k)->Option.getOr(0.)
  let at = (x, y) =>
    Array.fromInitializer(~length=ribbons.lines.vertices, index => index)->Array.filter(vertex =>
      Math.abs(floatOf(vertex, 0) -. x) < 1e-3 && Math.abs(floatOf(vertex, 1) -. y) < 1e-3
    )
  let all = (vertices, k, expected) => {
    expect(vertices->Array.length > 0).toBe(true)
    vertices->Array.forEach(vertex =>
      expect(Math.abs(floatOf(vertex, k) -. expected) < 1e-3).toBe(true)
    )
  }
  step("the vertices at ({number},{number}) lie {number} along their stroke", (x, y, along) =>
    all(at(x, y), 8, along)
  )
  step("the vertices at ({number},{number}) were written at {number} s", (x, y, time) =>
    all(at(x, y), 9, time)
  )
  step("the vertices at ({number},{number}) were written long ago", (x, y) =>
    all(at(x, y), 9, Ribbons.never)
  )
  step("the vertices of the stroke {string} have the number {number}", (name, seed) => {
    let index = ribbons.places->Dict.get(idOf(name))->Option.getOrThrow
    let (start, count) = ribbons.ranges->Array.getUnsafe(index)
    let vertices = Array.fromInitializer(
      ~length=count,
      k => TypedArray.get(ribbons.lines.indices, start + k)->Option.getOr(0),
    )
    all(vertices, 10, seed)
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
  step("the live ribbon does not cover ({number},{number})", (x, y) =>
    expect(Ribbons.liveCovers(live, point(x, y))).toBe(false)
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
  let numbers = text =>
    switch text->String.split(" ")->Array.map(word => Float.parseFloat(word)) {
    | [a, b, c, d] => (a, b, c, d)
    | _ => throw(Failure(`four numbers, not "${text}"`))
    }
  step("the host gives the numbers {string}", text => pad.host = numbers(text))
  step("the host's numbers are {string}", text => {
    let (a, b, c, d) = pad.host
    expect((a, b, c, d)).toEqual(numbers(text))
  })
  step("every shader of a ribbon, particles and screen pass declares {string}", line => {
    let passes: array<Effect.pass> = [
      Ribbon({}),
      Particles({count: 1, vertex: "Spark spark(int id) { return none(id); }"}),
      Screen({fragment: "vec4 fragment(vec2 at) { return below(at); }"}),
    ]
    passes->Array.forEach(pass => {
      let (vertex, fragment) = Effect.sources(pass)->Option.getOrThrow
      expect(vertex->String.includes(line)).toBe(true)
      expect(fragment->String.includes(line)).toBe(true)
    })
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

  let shots: array<Pad.shot> = []
  let picture = ref(None)
  let shot = () => shots->Array.at(-1)->Option.getOrThrow(~message="the painter drew no snapshot")
  step("a painter that keeps its snapshots", () =>
    pad.shoots = Some(shot => {
      shots->Array.push(shot)
      Some("picture")
    })
  )
  step("the host asks a snapshot of {number} by {number} at ({number},{number}) with scale {number}", (
    width,
    height,
    x,
    y,
    scale,
  ) =>
    picture := Pad.shoot(pad, ~x, ~y, ~width, ~height, ~scale)
  )
  step("the painter draws from ({number},{number}) with {number} pixels for each unit", (x, y, k) =>
    expect((shot().x, shot().y, shot().k)).toEqual((x, y, k))
  )
  step("the painter draws {number} by {number} pixels", (w, h) =>
    expect((Int.toFloat(shot().w), Int.toFloat(shot().h))).toEqual((w, h))
  )
  step("the host gets no picture", () => expect(picture.contents).toEqual(None))
})
