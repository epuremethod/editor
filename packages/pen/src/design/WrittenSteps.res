open EpureVitest

// Steps for Written.feature. A text is 16 high and 2000 wide unless the
// scenario says otherwise.

let size = 16.

let fontOf = name =>
  switch name {
  | "Hershey" => Hershey.font
  | "Latin Modern" => LatinModern.font
  | _ => JsError.throwWithMessage(`no font named ${name}`)
  }

let least = values => values->Array.reduce(infinity, Math.min)
let most = values => values->Array.reduce(neg_infinity, Math.max)

given1("the font {string}", ({step}, name) => {
  let font = fontOf(name)
  let text = ref("")
  let height = ref(size)
  let result: ref<result<Written.written, string>> = ref(Error("Nothing is written."))
  let again: ref<option<result<Written.written, string>>> = ref(None)
  // The sign or the bar that "they" and "it" name.
  let subject: ref<option<Written.placed>> = ref(None)

  let writes = (written, ~at=size, ~width=2000.) => {
    text := written
    height := at
    result := Written.places(written, ~font, ~size=at, ~width)
  }
  let written = () =>
    switch result.contents {
    | Ok(written) => written
    | Error(reason) => JsError.throwWithMessage(reason)
    }
  let refusal = () =>
    switch result.contents {
    | Ok(_) => "The host wrote the text."
    | Error(reason) => reason
    }
  let strokes = () => Written.strokes(written())
  let signs = sign => written().signs->Array.filter(one => one.sign == sign && !one.bar)
  let one = sign =>
    signs(sign)->Array.get(0)->Option.getOrThrow(~message=`no sign ${sign} is written`)
  let strokesOf = sign =>
    Written.strokes({...written(), signs: [one(sign)]})
  let curvesOf = sign =>
    strokesOf(sign)->Array.flatMap(stroke =>
      switch stroke.line {
      | Some(Bezier(curves)) => curves
      | _ => []
      }
    )
  let bar = () =>
    written().signs->Array.find(one => one.bar)->Option.getOrThrow(~message="no bar is written")
  let lines = sign => signs(sign)->Array.map(one => one.line)
  let box = Written.boxOf
  // A sign is smaller when its box covers less: a digit is taller than an x.
  let extent = sign => {
    let {left, right, top, bottom} = box(sign)
    (right -. left) *. (bottom -. top)
  }
  let sourceOf = (sign, nth) => signs(sign)->Array.get(nth)->Option.map(one => one.source)

  step("the host writes {string}", text => writes(text))
  step("the host writes {string} at the height {number}", (text, at) => writes(text, ~at))
  step("the host writes {string} in a width of {number}", (text, width) => writes(text, ~width))
  step("the host writes a text of {number} words in a width of {number}", (count: float, width) =>
    writes(Array.make(~length=count->Float.toInt, "ouvert")->Array.join(" "), ~width)
  )
  step("the host writes {string} in a width that holds one word", text =>
    writes(text, ~width=10.)
  )
  step("the host writes {string} twice", text => {
    writes(text)
    again := Some(result.contents)
    writes(text)
  })

  // Every font.
  step("no stroke is beyond {number}", (width: float) =>
    expect(most(written().signs->Array.map(sign => box(sign).right))).toBeLessThanOrEqual(width)
  )
  step("the text has several lines, each under the one before", () => {
    let bases = written().bases
    expect(bases->Array.length).toBeGreaterThan(1.)
    expect(bases).toEqual(bases->Array.toSorted(Float.compare))
    expect(bases->Set.fromArray->Set.size).toBe(bases->Array.length)
  })
  step("each word is whole on its own line", () =>
    expect(written().signs->Array.map(sign => sign.line)).toEqual(
      text.contents
      ->String.split(" ")
      ->Array.flatMapWithIndex((word, line) => Array.make(~length=word->String.length, line)),
    )
  )
  step("the strokes of {string} are smaller than the strokes of {string}", (small, large) => {
    expect(extent(one(small))).toBeLessThan(extent(one(large)))
    subject := Some(one(small))
  })
  step("they are at the right of {string}, and lower", letter => {
    let index = subject.contents->Option.getOrThrow
    expect(box(index).left).toBeGreaterThan(box(one(letter)).right -. 1.)
    expect(box(index).bottom).toBeGreaterThan(box(one(letter)).bottom)
  })
  step("the strokes of {string} stand on the base of the line of {string}", (letter, word) => {
    let first = one(word->String.slice(~start=0, ~end=1))
    let base = written().bases->Array.getUnsafe(first.line)
    expect(one(letter).line).toBe(first.line)
    expect(box(one(letter)).bottom).toBeCloseTo(base, ~digits=0)
  })
  step("the formula is alone on its line", () => {
    expect(written().bases->Array.length).toBe(3)
    expect(lines("A")).toEqual([0])
    expect(lines("f")).toEqual([1])
    expect(lines("p")).toEqual([2])
    expect(
      written().signs->Array.every(sign => sign.line != 1 || sign.source == Written.MathJax),
    ).toBe(true)
  })
  step("its middle is at {number}", (middle: float) => {
    let formula = written().signs->Array.filter(sign => sign.line == 1)->Array.map(box)
    let left = least(formula->Array.map(one => one.left))
    let right = most(formula->Array.map(one => one.right))
    expect(Math.abs((left +. right) /. 2. -. middle)).toBeLessThan(size)
  })
  step("the two results are the same", () => {
    expect(result.contents->Result.isOk).toBe(true)
    expect(again.contents).toEqual(Some(result.contents))
  })
  step("each stroke has the time {number}", (time: float) => {
    expect(strokes()->Array.length).toBeGreaterThan(0.)
    expect(
      strokes()->Array.every(stroke => stroke.raw->Array.every(point => point.t == Some(time))),
    ).toBe(true)
  })
  step("the host is refused with the reason of the formula", () =>
    expect(refusal()).toBe(`The formula "\\frac{a}{" is refused: Missing close brace`)
  )
  step("the host is refused with {string}", reason => expect(refusal()).toBe(reason))

  // A line font.
  step("each of the {number} letters has a stroke at least", (count: float) => {
    expect(written().signs->Array.length).toBe(count->Float.toInt)
    expect(
      written().signs->Array.every(sign =>
        switch sign.drawing {
        | Lines(lines) => lines->Array.length >= 1
        | Area(_) => false
        }
      ),
    ).toBe(true)
  })
  step("no stroke is a paint area", () => {
    expect(strokes()->Array.length).toBeGreaterThan(0.)
    expect(strokes()->Array.some(Pad.isArea)).toBe(false)
  })
  step("the strokes stay between the top and the base of the line, but the accent", () => {
    let base = written().bases->Array.getUnsafe(0)
    let plain = written().signs->Array.filter(sign => sign.sign != "é")->Array.map(box)
    expect(least(plain->Array.map(one => one.top))).toBeGreaterThanOrEqual(
      base -. height.contents *. Written.ascent,
    )
    expect(most(plain->Array.map(one => one.bottom))).toBeLessThanOrEqual(base +. 0.5)
    expect(box(one("é")).top).toBeLessThan(base -. height.contents *. 0.7)
  })
  step("the letters follow each other from left to right", () => {
    let lefts = written().signs->Array.map(sign => box(sign).left)
    expect(lefts).toEqual(lefts->Array.toSorted(Float.compare))
  })
  step("a stroke is over the strokes of {string}", letter => {
    let accented = written().signs->Array.getUnsafe(0)
    let plain = switch Written.places(letter, ~font, ~size, ~width=2000.) {
    | Ok(written) => written.signs->Array.getUnsafe(0)
    | Error(reason) => JsError.throwWithMessage(reason)
    }
    switch accented.drawing {
    | Lines(lines) =>
      expect(
        lines->Array.some(line => line->Array.every(((_, y)) => y < box(plain).top)),
      ).toBe(true)
    | Area(_) => JsError.throwWithMessage("the sign is a paint area")
    }
  })
  step("the second {string} leans to the right, and the first does not", letter =>
    expect(signs(letter)->Array.map(sign => sign.slanted)).toEqual([false, true])
  )
  step("the strokes of {string} are over a straight stroke", letter => {
    switch bar().drawing {
    | Lines([[_, _]]) => ()
    | _ => JsError.throwWithMessage("the bar is not one straight stroke")
    }
    expect(box(one(letter)).bottom).toBeLessThan(box(bar()).top)
    subject := Some(bar())
  })
  step("the strokes of {string} are under it", letter =>
    expect(box(one(letter)).top).toBeGreaterThan(box(subject.contents->Option.getOrThrow).bottom)
  )

  // The curves of a line font.
  step("the strokes of {string} are curves", letter => {
    let strokes = strokesOf(letter)
    expect(strokes->Array.length).toBeGreaterThan(0.)
    expect(
      strokes->Array.every(stroke =>
        switch stroke.line {
        | Some(Bezier(curves)) => curves->Array.length > 1
        | _ => false
        }
      ),
    ).toBe(true)
  })
  step("every point of the drawing of {string} is on its strokes", letter => {
    let samples =
      curvesOf(letter)->Array.flatMap(curve =>
        Array.fromInitializer(~length=65, k => Ink.bezier(curve, Int.toFloat(k) /. 64.))
      )
    expect(samples->Array.length).toBeGreaterThan(0.)
    Written.pointsOf(one(letter))->Array.forEach(((x, y)) => {
      let nearest = samples->Array.reduce(infinity, (best, p) =>
        Math.min(best, Math.hypot(p.x -. x, p.y -. y))
      )
      expect(nearest).toBeLessThan(0.01)
    })
  })
  step("the stroke of {string} turns sharply at its bottom", letter => {
    let curves = curvesOf(letter)
    let lowest = curves->Array.reduce(neg_infinity, (most, c) => Math.max(most, Math.max(c.p0.y, c.p3.y)))
    let at = (p: Ink.point) => Math.abs(p.y -. lowest) < 1e-9
    // The ways the curves leave the lowest point.
    let ways = curves->Array.flatMap(c => {
      let leaves = (from: Ink.point, toward: Ink.point) => (toward.x -. from.x, toward.y -. from.y)
      [...(at(c.p0) ? [leaves(c.p0, c.c1)] : []), ...(at(c.p3) ? [leaves(c.p3, c.c2)] : [])]
    })
    expect(ways->Array.length).toBe(2)
    let ((ax, ay), (bx, by)) = (ways->Array.getUnsafe(0), ways->Array.getUnsafe(1))
    let between =
      Math.abs(Math.atan2(~y=ax *. by -. ay *. bx, ~x=ax *. bx +. ay *. by)) *. 180. /. Math.Constants.pi
    // A curve that goes on smoothly leaves a point both ways at 180°.
    expect(between).toBeLessThan(180. -. Smooth.corner)
  })
  step("the strokes of {string} are straight", letter => {
    let onChord = (c: Ink.cubic, p: Ink.point) => {
      let (dx, dy) = (c.p3.x -. c.p0.x, c.p3.y -. c.p0.y)
      Math.abs((p.x -. c.p0.x) *. dy -. (p.y -. c.p0.y) *. dx) /. Math.hypot(dx, dy) < 1e-9
    }
    let strokes = strokesOf(letter)
    expect(strokes->Array.length).toBeGreaterThan(0.)
    expect(
      strokes->Array.every(stroke =>
        switch stroke.line {
        | Some(Straight(_)) => true
        | Some(Bezier(curves)) => curves->Array.every(c => onChord(c, c.c1) && onChord(c, c.c2))
        | _ => false
        }
      ),
    ).toBe(true)
  })
  // A fill font.
  step("each of the {number} letters is one paint area", (count: float) => {
    expect(written().signs->Array.length).toBe(count->Float.toInt)
    expect(strokes()->Array.length).toBe(count->Float.toInt)
    expect(strokes()->Array.every(stroke => stroke.area == Some([]))).toBe(true)
  })
  step("the middle of {string} is not painted", letter => {
    // The pen's own paint area: the even-odd count of its fan.
    let sign = one(letter)
    let index = written().signs->Array.findIndex(one => one === sign)
    let stroke = strokes()->Array.getUnsafe(index)
    let mesh = Ribbon.make()
    let area = Area.adds(
      mesh,
      Ribbons.spots(stroke.raw),
      [],
      {half: 0., depth: 1., color: {r: 0, g: 0, b: 0, a: 255}},
    )
    let {left, right, top, bottom} = box(sign)
    let y = (top +. bottom) /. 2.
    let covers = x => Area.covers(mesh, area, {x, y})
    let row = Array.fromInitializer(~length=41, k =>
      left +. (right -. left) *. Int.toFloat(k) /. 40.
    )
    expect(covers((left +. right) /. 2.)).toBe(false)
    expect(row->Array.some(covers)).toBe(true)
  })
  step("the first {string} comes from the font", letter =>
    expect(sourceOf(letter, 0)).toEqual(Some(Written.Font))
  )
  step("the second {string} comes from MathJax", letter =>
    expect(sourceOf(letter, 1)).toEqual(Some(Written.MathJax))
  )
  step("the strokes of {string} are over a bar", letter => {
    switch bar().drawing {
    | Area(_) => ()
    | Lines(_) => JsError.throwWithMessage("the bar is not a paint area")
    }
    expect(box(one(letter)).bottom).toBeLessThan(box(bar()).top)
    subject := Some(bar())
  })
})
