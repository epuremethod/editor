// The binary file of a drawing, as the Pen page's Storage section describes
// it. Numbers are variable-length integers; a signed one is in zigzag form.
// Coordinates are in quarters of a pad unit. Each band is compressed alone,
// so an app can decompress only the bands it shows. Tagged parts, channels and
// ink kinds carry a byte length, so a reader skips what it does not know.

type bytes = Uint8Array.t

@get external byteCount: bytes => int = "length"
@get_index external byteAt: (bytes, int) => int = ""
@send external sliceBytes: (bytes, int, int) => bytes = "slice"
external toInts: bytes => array<int> = "Array.from"
@val external ofInts: array<int> => bytes = "Uint8Array.from"

let format = 2

/** A band is this many pad units high, and holds the strokes that start in it. */
let bandHeight = 2000.

@set external setPressure: (Ink.point, float) => unit = "p"
@set external setTime: (Ink.point, float) => unit = "t"
@set external setAltitude: (Ink.point, float) => unit = "altitude"
@set external setAzimuth: (Ink.point, float) => unit = "azimuth"

let quarter = (value: float) => Math.round(value *. 4.)->Float.toInt
let ofQuarter = (value: int) => Int.toFloat(value) /. 4.

/** A box edge as the file keeps it: the same value before and after a save. */
let onQuarter = (value: float) => Int.toFloat(quarter(value)) /. 4.

// Writing.

type writer = array<int>

let rec varint = (out: writer, value: int) =>
  if value < 128 {
    out->Array.push(value)
  } else {
    out->Array.push(mod(value, 128) + 128)
    varint(out, value / 128)
  }

let zigzag = (out: writer, value: int) => varint(out, value >= 0 ? value * 2 : value * -2 - 1)

let utf8: string => array<int> = %raw(`text => Array.from(new TextEncoder().encode(text))`)
let ofUtf8: array<int> => string = %raw(`values => new TextDecoder().decode(new Uint8Array(values))`)

let writesString = (out: writer, text: string) => {
  let values = utf8(text)
  varint(out, values->Array.length)
  values->Array.forEach(value => out->Array.push(value))
}

let writesColor = (out: writer, color: string) =>
  [1, 3, 5, 7]->Array.forEach(start => out->Array.push(Color.channel(color, start)))

let appends = (out: writer, more: array<int>) => more->Array.forEach(value => out->Array.push(value))

/** Raw deflate, or none where the browser has no such API. */
let deflates: bytes => promise<option<bytes>> = %raw(`async data => {
  if (typeof CompressionStream === "undefined") return undefined
  const stream = new Blob([data]).stream().pipeThrough(new CompressionStream("deflate-raw"))
  return new Uint8Array(await new Response(stream).arrayBuffer())
}`)

// A small raw inflate, so a file reads even where the browser has no
// decompression API.
let inflate: bytes => bytes = %raw(`function inflate(input) {
  let pos = 0, bit = 0, n = 0
  let out = new Uint8Array(Math.max(64, input.length * 4))
  const ensure = more => {
    if (n + more <= out.length) return
    const bigger = new Uint8Array(Math.max(out.length * 2, n + more))
    bigger.set(out)
    out = bigger
  }
  const bits = count => {
    let value = 0
    for (let i = 0; i < count; i++) {
      value |= ((input[pos] >> bit) & 1) << i
      if (++bit === 8) { bit = 0; pos++ }
    }
    return value
  }
  const huffman = lengths => {
    const count = new Uint16Array(16)
    for (const l of lengths) count[l]++
    count[0] = 0
    const offs = new Uint16Array(16)
    for (let i = 1; i < 15; i++) offs[i + 1] = offs[i] + count[i]
    const symbol = new Uint16Array(lengths.length)
    lengths.forEach((l, s) => { if (l) symbol[offs[l]++] = s })
    return {count, symbol}
  }
  const decode = h => {
    let code = 0, first = 0, index = 0
    for (let len = 1; len <= 15; len++) {
      code |= bits(1)
      const count = h.count[len]
      if (code - count < first) return h.symbol[index + (code - first)]
      index += count
      first += count
      first <<= 1
      code <<= 1
    }
    throw new Error("inflate: bad code")
  }
  const lbase = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258]
  const lext = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0]
  const dbase = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577]
  const dext = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13]
  const codes = (lengths, distances) => {
    for (;;) {
      const sym = decode(lengths)
      if (sym < 256) { ensure(1); out[n++] = sym }
      else if (sym === 256) return
      else {
        const s = sym - 257
        const len = lbase[s] + bits(lext[s])
        const d = decode(distances)
        const dist = dbase[d] + bits(dext[d])
        ensure(len)
        for (let i = 0; i < len; i++) { out[n] = out[n - dist]; n++ }
      }
    }
  }
  let last
  do {
    last = bits(1)
    const type = bits(2)
    if (type === 0) {
      if (bit) { bit = 0; pos++ }
      const len = input[pos] | (input[pos + 1] << 8)
      pos += 4
      ensure(len)
      out.set(input.subarray(pos, pos + len), n)
      n += len
      pos += len
    } else if (type === 1) {
      const l = new Array(288), d = new Array(30).fill(5)
      for (let i = 0; i < 288; i++) l[i] = i < 144 ? 8 : i < 256 ? 9 : i < 280 ? 7 : 8
      codes(huffman(l), huffman(d))
    } else {
      const nlen = bits(5) + 257, ndist = bits(5) + 1, ncode = bits(4) + 4
      const order = [16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15]
      const code = new Array(19).fill(0)
      for (let i = 0; i < ncode; i++) code[order[i]] = bits(3)
      const lengthCode = huffman(code)
      const lengths = []
      while (lengths.length < nlen + ndist) {
        const sym = decode(lengthCode)
        if (sym < 16) lengths.push(sym)
        else {
          let prev = 0, count
          if (sym === 16) { prev = lengths[lengths.length - 1]; count = 3 + bits(2) }
          else if (sym === 17) count = 3 + bits(3)
          else count = 11 + bits(7)
          while (count--) lengths.push(prev)
        }
      }
      codes(huffman(lengths.slice(0, nlen)), huffman(lengths.slice(nlen)))
    }
  } while (!last)
  return out.subarray(0, n)
}`)

// A band's strokes.

/** The start point of a line, and its curve ends or straight points. */
let startOf = (line: Ink.line): option<Ink.point> =>
  switch line {
  | Single(one) => Some(one)
  | Straight(points) => points[0]
  | Bezier(curves) => curves[0]->Option.map(c => c.p0)
  }

let endsOf = (line: Ink.line): array<Ink.point> =>
  switch line {
  | Single(_) => []
  | Straight(points) => points->Array.slice(~start=1)
  | Bezier(curves) => curves->Array.map(c => c.p3)
  }

let pressure = (point: Ink.point) => Math.round(point.p *. 100.)->Float.toInt

let time = (point: Ink.point) => point.t->Option.mapOr(0, value => Math.round(value)->Float.toInt)

type prepared = {
  stroke: Pad.stroke,
  order: int,
  line: Ink.line,
  brush: Brush.t,
  ink: Ink.ink,
  width: int,
  box: Ink.bounds,
}

let inkKey = (ink: Ink.ink) =>
  switch ink {
  | Cell({palette, place, light, dark}) => `c|${palette}|${place->Int.toString}|${light}|${dark}`
  | Plain(color) => `p|${color}`
  | Lane({lane, light, dark}) => `l|${lane->Int.toString}|${light}|${dark}`
  }

/** An ink: its fallback color, then its kind and its own data. */
let writesInk = (out: writer, ink: Ink.ink) => {
  let data: writer = []
  let (fallback, kind) = switch ink {
  | Cell({palette, place, light, dark}) => {
      writesString(data, palette)
      varint(data, place)
      writesColor(data, dark)
      (light, 0)
    }
  | Plain(color) => (color, 1)
  | Lane({lane, light, dark}) => {
      varint(data, lane)
      writesColor(data, dark)
      (light, 2)
    }
  }
  writesColor(out, fallback)
  varint(out, kind)
  varint(out, data->Array.length)
  appends(out, data)
}

let flagsOf = (~straight, ~area, ~dot, ~pressure) =>
  (straight ? 1 : 0) + (area ? 2 : 0) + (dot ? 4 : 0) + (pressure ? 8 : 0)

/** The places of a stroke: its curves or straight points, then the cuts of a
 * paint area. */
let writesCurves = (out: writer, prepared: prepared) => {
  let start = startOf(prepared.line)->Option.getOr({x: 0., y: 0., p: 1.})
  let startX = quarter(start.x)
  let startY = quarter(start.y)
  let last = ref((startX, startY))
  zigzag(out, startX)
  zigzag(out, startY)
  let point = (x, y) => {
    let (qx, qy) = (quarter(x), quarter(y))
    let (lx, ly) = last.contents
    zigzag(out, qx - lx)
    zigzag(out, qy - ly)
    last := (qx, qy)
  }
  switch prepared.line {
  | Single(_) => ()
  | Straight(points) => points->Array.slice(~start=1)->Array.forEach(one => point(one.x, one.y))
  | Bezier(curves) =>
    curves->Array.forEach(c => {
      point(c.c1.x, c.c1.y)
      point(c.c2.x, c.c2.y)
      point(c.p3.x, c.p3.y)
    })
  }
  prepared.stroke.area->Option.forEach(cuts => {
    varint(out, cuts->Array.length)
    cuts->Array.forEach((cut: Ink.cut) => {
      point(cut.a.x, cut.a.y)
      point(cut.b.x, cut.b.y)
      varint(out, Math.round(cut.width *. 100.)->Float.toInt)
    })
  })
}

let hundredths = value => Math.round(value *. 100.)->Float.toInt

/** The channels of a stroke: one value at its start and one at each curve end,
 * the first whole and the next as differences. Pressure and time are written
 * only if asked; altitude and azimuth only if the points hold them. */
let writesChannels = (out: writer, prepared: prepared, ~pressured, ~timed) => {
  let start = startOf(prepared.line)->Option.getOr({x: 0., y: 0., p: 1.})
  let points = [start, ...endsOf(prepared.line)]
  let channel = (id, on, value) => on ? Some((id, value)) : None
  let tilted = points->Array.some(one => one.altitude != None || one.azimuth != None)
  let channels =
    [
      channel(1, pressured, pressure),
      channel(2, timed, time),
      channel(3, tilted, (one: Ink.point) => one.altitude->Option.mapOr(0, hundredths)),
      channel(4, tilted, (one: Ink.point) => one.azimuth->Option.mapOr(0, hundredths)),
    ]->Array.filterMap(one => one)
  varint(out, channels->Array.length)
  channels->Array.forEach(((id, value)) => {
    let values: writer = []
    let previous = ref(0)
    points->Array.forEach(one => {
      let next = value(one)
      zigzag(values, next - previous.contents)
      previous := next
    })
    varint(out, id)
    varint(out, values->Array.length)
    appends(out, values)
  })
}

let writesStroke = (
  out: writer,
  prepared: prepared,
  ~inks: Dict.t<int>,
  ~brushes: Dict.t<int>,
  ~widths: Dict.t<int>,
  ~previous: int,
  ~bandTop: int,
  ~pressured,
  ~timed,
) => {
  let straight = switch prepared.line {
  | Straight(_) => true
  | _ => false
  }
  let dot = switch prepared.line {
  | Single(_) => true
  | _ => false
  }
  let area = prepared.stroke.area != None
  varint(out, prepared.order - previous)
  varint(out, inks->Dict.getUnsafe(inkKey(prepared.ink)))
  varint(out, brushes->Dict.getUnsafe(prepared.brush.id))
  varint(out, widths->Dict.getUnsafe(prepared.width->Int.toString))
  let pressure = pressured && prepared.stroke.pressure == Some(true)
  varint(out, flagsOf(~straight, ~area, ~dot, ~pressure))
  let box = prepared.box
  let left = Math.floor(onQuarter(box.left))
  let top = Math.floor(onQuarter(box.top))
  zigzag(out, left->Float.toInt)
  zigzag(out, top->Float.toInt - bandTop)
  varint(out, Math.Int.max(0, Math.ceil(onQuarter(box.right) -. left)->Float.toInt))
  varint(out, Math.Int.max(0, Math.ceil(onQuarter(box.bottom) -. top)->Float.toInt))
  let curves: writer = []
  writesCurves(curves, prepared)
  let channels: writer = []
  writesChannels(channels, prepared, ~pressured, ~timed)
  let count = switch prepared.line {
  | Single(_) => 0
  | Straight(points) => points->Array.length - 1
  | Bezier(curves) => curves->Array.length
  }
  varint(out, count)
  varint(out, curves->Array.length + channels->Array.length)
  varint(out, curves->Array.length)
  appends(out, curves)
  appends(out, channels)
}

/** The pieces of one cut share an order number in memory: in the file each
 * stroke needs its own number, so a tie moves up by one. */
let prepares = (strokes: array<Pad.stroke>, settings: Ink.settings) => {
  let prepared = strokes->Array.mapWithIndex((stroke, index): prepared => {
    let line = Pad.lineOf(stroke, settings)
    {
      stroke,
      order: stroke.order->Option.getOr((index + 1) * 16),
      line,
      brush: Pad.brushOf(stroke),
      ink: stroke.ink->Option.getOr(Ink.textInk),
      width: Math.round(Pad.widthOf(stroke, settings) *. 100.)->Float.toInt,
      box: Ink.lineBox(line),
    }
  })
  let highest = ref(-1)
  prepared
  ->Array.toSorted((a, b) => Int.toFloat(a.order) -. Int.toFloat(b.order))
  ->Array.map(one => {
    let order = Math.Int.max(one.order, highest.contents + 1)
    highest := order
    {...one, order}
  })
}

let bandOf = (prepared: prepared) =>
  startOf(prepared.line)->Option.mapOr(0, start => Math.floor(start.y /. bandHeight)->Float.toInt)

let tableOf = (values: array<'a>, keyOf: 'a => string) => {
  let index = Dict.make()
  let table = []
  values->Array.forEach(value => {
    let key = keyOf(value)
    if index->Dict.get(key)->Option.isNone {
      index->Dict.set(key, table->Array.length)
      table->Array.push(value)
    }
  })
  (table, index)
}

/** A line as a reader reads it, on quarters of a pad unit. */
let onQuarters = (line: Ink.line) => {
  let on = (point: Ink.point) => {...point, x: onQuarter(point.x), y: onQuarter(point.y)}
  switch line {
  | Single(one) => Ink.Single(on(one))
  | Straight(points) => Straight(points->Array.map(on))
  | Bezier(curves) => Bezier(curves->Array.map(c => {...c, p0: on(c.p0), c1: on(c.c1), c2: on(c.c2), p3: on(c.p3)}))
  }
}

/** The box of a stroke's ink as a reader draws it: a line with its widest
 * half width, as the painter's R-tree holds it, or a paint area's outline. */
let inkBoxOf = (prepared: prepared, settings: Ink.settings) => {
  let line = onQuarters(prepared.line)
  switch prepared.stroke.area {
  | Some(_) => Ink.lineBox(line)
  | None => {
      let (_, box) = Ribbons.inkBoxOf(prepared.stroke, line, ~settings)
      box
    }
  }
}

/** A band's box in quarters of a pad unit, rounded outward: left, top,
 * right, bottom. */
let writesBox = (out: writer, box: Ink.bounds) =>
  if box.left <= box.right && box.top <= box.bottom {
    zigzag(out, Math.floor(box.left *. 4.)->Float.toInt)
    zigzag(out, Math.floor(box.top *. 4.)->Float.toInt)
    zigzag(out, Math.ceil(box.right *. 4.)->Float.toInt)
    zigzag(out, Math.ceil(box.bottom *. 4.)->Float.toInt)
  } else {
    [0, 0, 0, 0]->Array.forEach(value => zigzag(out, value))
  }

/** The file of these strokes, with pressure and time only if asked, and the
 * box of each band unless asked not to, as an older pen wrote it: a band is
 * stored raw if the browser cannot deflate it. */
let encode = async (
  strokes: array<Pad.stroke>,
  settings: Ink.settings,
  ~withPressure=false,
  ~withTime=false,
  ~withBoxes=true,
): bytes => {
  let prepared = prepares(strokes, settings)
  let (inkTable, inks) = tableOf(prepared->Array.map(one => one.ink), inkKey)
  let (brushTable, brushes) = tableOf(prepared->Array.map(one => one.brush), one => one.id)
  let (widthTable, widths) = tableOf(prepared->Array.map(one => one.width), one => Int.toString(one))
  let groups = Dict.make()
  prepared->Array.forEach(one => {
    let key = bandOf(one)->Int.toString
    switch groups->Dict.get(key) {
    | Some(group) => group->Array.push(one)
    | None => groups->Dict.set(key, [one])
    }
  })
  let numbers =
    groups->Dict.keysToArray->Array.map(key => key->Int.fromString->Option.getOr(0))->Array.toSorted((a, b) =>
      Int.toFloat(a) -. Int.toFloat(b)
    )
  let bands = []
  for index in 0 to numbers->Array.length - 1 {
    let number = numbers->Array.getUnsafe(index)
    let group = groups->Dict.getUnsafe(number->Int.toString)->Array.toSorted((a, b) =>
      Int.toFloat(a.order) -. Int.toFloat(b.order)
    )
    let bandTop = number * bandHeight->Float.toInt
    let previous = ref(0)
    let body: writer = []
    group->Array.forEach(one => {
      writesStroke(body, one, ~inks, ~brushes, ~widths, ~previous=previous.contents, ~bandTop, ~pressured=withPressure, ~timed=withTime)
      previous := one.order
    })
    let lowest = group->Array.reduce(Float.Constants.negativeInfinity, (most, one) => Math.max(most, onQuarter(one.box.bottom)))
    let raw = ofInts(body)
    let deflated = await deflates(raw)
    let (data, compressed) = switch deflated {
    | Some(data) => (data, true)
    | None => (raw, false)
    }
    let box = group->Array.reduce(Ink.empty, (box, one) => Rtree.union(box, inkBoxOf(one, settings)))
    bands->Array.push((number, lowest, group->Array.length, data, compressed, box))
  }
  let inkPart: writer = []
  varint(inkPart, inkTable->Array.length)
  inkTable->Array.forEach(one => writesInk(inkPart, one))
  let brushPart: writer = []
  varint(brushPart, brushTable->Array.length)
  brushTable->Array.forEach((one: Brush.t) => {
    writesString(brushPart, one.id)
    varint(brushPart, Math.round(one.opacity *. 100.)->Float.toInt)
  })
  let widthPart: writer = []
  varint(widthPart, widthTable->Array.length)
  widthTable->Array.forEach(one => varint(widthPart, one))
  let bandPart: writer = []
  varint(bandPart, bands->Array.length)
  bands->Array.forEach(((number, lowest, count, data, compressed, _)) => {
    zigzag(bandPart, number)
    zigzag(bandPart, Math.ceil(lowest)->Float.toInt)
    varint(bandPart, count)
    varint(bandPart, data->byteCount * 2 + (compressed ? 1 : 0))
  })
  let header: writer = []
  varint(header, format)
  let boxPart: writer = []
  bands->Array.forEach(((_, _, _, _, _, box)) => writesBox(boxPart, box))
  let parts = [(1, inkPart), (2, brushPart), (3, widthPart), (4, bandPart)]
  if withBoxes {
    parts->Array.push((5, boxPart))
  }
  varint(header, parts->Array.length)
  parts->Array.forEach(((tag, part)) => {
    varint(header, tag)
    varint(header, part->Array.length)
    appends(header, part)
  })
  let body = bands->Array.flatMap(((_, _, _, data, _, _)) => toInts(data))
  ofInts([...header, ...body])
}

// Reading.

type reader = {data: bytes, mutable at: int}

let rec readsVarint = (r: reader, ~shift=1, ~sum=0) => {
  let byte = r.data->byteAt(r.at)
  r.at = r.at + 1
  if byte < 128 {
    sum + byte * shift
  } else {
    readsVarint(r, ~shift=shift * 128, ~sum=sum + (byte - 128) * shift)
  }
}

let readsZigzag = (r: reader) => {
  let value = readsVarint(r)
  mod(value, 2) == 0 ? value / 2 : -(value + 1) / 2
}

let readsString = (r: reader) => {
  let length = readsVarint(r)
  let values = Array.fromInitializer(~length, index => r.data->byteAt(r.at + index))
  r.at = r.at + length
  ofUtf8(values)
}

let readsColor = (r: reader) => {
  let digit = index => {
    let text = r.data->byteAt(r.at + index)->Int.toString(~radix=16)
    text->String.length == 1 ? "0" ++ text : text
  }
  let color = `#${digit(0)}${digit(1)}${digit(2)}${digit(3)}`
  r.at = r.at + 4
  color
}

/** An ink. A reader draws the fallback color of a kind it does not know. */
let readsInk = (r: reader): Ink.ink => {
  let fallback = readsColor(r)
  let kind = readsVarint(r)
  let length = readsVarint(r)
  let finish = r.at + length
  let ink: Ink.ink = switch kind {
  | 0 => {
      let palette = readsString(r)
      let place = readsVarint(r)
      let dark = readsColor(r)
      Cell({palette, place, light: fallback, dark})
    }
  | 2 => {
      let lane = readsVarint(r)
      let dark = readsColor(r)
      Lane({lane, light: fallback, dark})
    }
  | _ => Plain(fallback)
  }
  r.at = finish
  ink
}

/** The table of bands, and where the bands start. A band's box holds its
 * ink: a file from an older pen has none. */
type band = {
  number: int,
  lowest: float,
  strokes: int,
  length: int,
  deflated: bool,
  offset: int,
  box: option<Ink.bounds>,
}

type table = {
  inks: array<Ink.ink>,
  brushes: array<Brush.t>,
  widths: array<float>,
  bands: array<band>,
  data: bytes,
}

/** Reads the header and the table of bands, without decompressing a band. */
let table = (data: bytes): table => {
  let r = {data, at: 0}
  let read = readsVarint(r)
  if read != format {
    JsError.throwWithMessage(`not a pen file of format ${format->Int.toString}`)
  }
  let inks = ref([])
  let brushes: ref<array<Brush.t>> = ref([])
  let widths = ref([])
  let entries = ref([])
  let boxes = ref([])
  let parts = readsVarint(r)
  for _ in 1 to parts {
    let tag = readsVarint(r)
    let length = readsVarint(r)
    let finish = r.at + length
    switch tag {
    | 1 => inks := Array.fromInitializer(~length=readsVarint(r), _ => readsInk(r))
    | 2 =>
      brushes :=
        Array.fromInitializer(~length=readsVarint(r), _ => {
          let id = readsString(r)
          let opacity = Int.toFloat(readsVarint(r)) /. 100.
          ({id, opacity}: Brush.t)
        })
    | 3 => widths := Array.fromInitializer(~length=readsVarint(r), _ => Int.toFloat(readsVarint(r)) /. 100.)
    | 4 =>
      entries :=
        Array.fromInitializer(~length=readsVarint(r), _ => {
          let number = readsZigzag(r)
          let lowest = Int.toFloat(readsZigzag(r))
          let strokes = readsVarint(r)
          let coded = readsVarint(r)
          (number, lowest, strokes, coded / 2, mod(coded, 2) == 1)
        })
    | 5 =>
      while r.at < finish {
        let left = ofQuarter(readsZigzag(r))
        let top = ofQuarter(readsZigzag(r))
        let right = ofQuarter(readsZigzag(r))
        let bottom = ofQuarter(readsZigzag(r))
        boxes.contents->Array.push(({left, top, right, bottom}: Ink.bounds))
      }
    | _ => ()
    }
    r.at = finish
  }
  let bands = []
  let offset = ref(r.at)
  entries.contents->Array.forEachWithIndex(((number, lowest, strokes, length, deflated), index) => {
    let box = boxes.contents[index]
    bands->Array.push({number, lowest, strokes, length, deflated, offset: offset.contents, box})
    offset := offset.contents + length
  })
  {inks: inks.contents, brushes: brushes.contents, widths: widths.contents, bands, data}
}

/** The bands that meet a view. A band with no box may meet any view. */
let bandsIn = (file: table, view: Ink.bounds) =>
  file.bands->Array.filter(band => band.box->Option.mapOr(true, box => Ink.near(box, view, 0.)))

let readsPoint = (r: reader, last: ref<(int, int)>): Ink.point => {
  let (lx, ly) = last.contents
  let (x, y) = (lx + readsZigzag(r), ly + readsZigzag(r))
  last := (x, y)
  {x: ofQuarter(x), y: ofQuarter(y), p: 1.}
}

/** The strokes of one band, decompressed: a stroke's `raw` holds points along
 * its curves. */
let readsBand = (file: table, band: band): array<Pad.stroke> => {
  let slice = file.data->sliceBytes(band.offset, band.offset + band.length)
  let body = band.deflated ? inflate(slice) : slice
  let r = {data: body, at: 0}
  let bandTop = band.number * bandHeight->Float.toInt
  let previous = ref(0)
  Array.fromInitializer(~length=band.strokes, _ => {
    let order = previous.contents + readsVarint(r)
    previous := order
    let ink = file.inks->Array.getUnsafe(readsVarint(r))
    let brush = file.brushes->Array.getUnsafe(readsVarint(r))
    let width = file.widths->Array.getUnsafe(readsVarint(r))
    let flags = readsVarint(r)
    let straight = mod(flags, 2) == 1
    let isArea = mod(flags / 2, 2) == 1
    let dot = mod(flags / 4, 2) == 1
    let pressure = mod(flags / 8, 2) == 1
    ignore(readsZigzag(r))
    ignore(readsZigzag(r) + bandTop)
    ignore(readsVarint(r))
    ignore(readsVarint(r))
    let count = readsVarint(r)
    let length = readsVarint(r)
    let curveBytes = readsVarint(r)
    let curvesEnd = r.at + curveBytes
    let finish = r.at + length
    let x = readsZigzag(r)
    let y = readsZigzag(r)
    let start = (x, y)
    let last = ref(start)
    let startPoint: Ink.point = {x: ofQuarter(x), y: ofQuarter(y), p: 1.}
    let ends = []
    let line: Ink.line = if dot {
      Single(startPoint)
    } else if straight {
      Straight([
        startPoint,
        ...Array.fromInitializer(~length=count, _ => {
          let one = readsPoint(r, last)
          ends->Array.push(one)
          one
        }),
      ])
    } else {
      let previous = ref(startPoint)
      Bezier(
        Array.fromInitializer(~length=count, _ => {
          let c1 = readsPoint(r, last)
          let c2 = readsPoint(r, last)
          let p3 = readsPoint(r, last)
          ends->Array.push(p3)
          let curve: Ink.cubic = {p0: previous.contents, c1, c2, p3, from: 0, to: 0}
          previous := p3
          curve
        }),
      )
    }
    let area = if isArea {
      let cuts = readsVarint(r)
      Some(
        Array.fromInitializer(~length=cuts, _ => {
          let a = readsPoint(r, last)
          let b = readsPoint(r, last)
          let width = Int.toFloat(readsVarint(r)) /. 100.
          ({a, b, width}: Ink.cut)
        }),
      )
    } else {
      None
    }
    r.at = curvesEnd
    let points = [startPoint, ...ends]
    let readsEach = (write: (Ink.point, float) => unit) => {
      let value = ref(0)
      points->Array.forEach(point => {
        value := value.contents + readsZigzag(r)
        write(point, Int.toFloat(value.contents))
      })
    }
    let channels = readsVarint(r)
    for _ in 1 to channels {
      let id = readsVarint(r)
      let bytes = readsVarint(r)
      let channelEnd = r.at + bytes
      switch id {
      | 1 => readsEach((point, value) => point->setPressure(value /. 100.))
      | 2 => readsEach((point, value) => point->setTime(value))
      | 3 => readsEach((point, value) => point->setAltitude(value /. 100.))
      | 4 => readsEach((point, value) => point->setAzimuth(value /. 100.))
      | _ => ()
      }
      r.at = channelEnd
    }
    r.at = finish
    let stroke: Pad.stroke = {
      id: order->Int.toString,
      order,
      raw: Ink.along(line),
      ink,
      brush,
      width,
      line,
      area: ?area,
      pressure: ?(pressure ? Some(true) : None),
    }
    stroke
  })
}

/** Every stroke of a file, in the time order of their numbers. */
let decode = (data: bytes): array<Pad.stroke> => {
  let file = table(data)
  file.bands
  ->Array.flatMap(band => readsBand(file, band))
  ->Array.toSorted((a, b) => Int.toFloat(a.order->Option.getOr(0)) -. Int.toFloat(b.order->Option.getOr(0)))
}

let toBase64: bytes => string = %raw(`bytes => {
  let text = ""
  for (let i = 0; i < bytes.length; i += 32766) text += String.fromCharCode.apply(null, bytes.subarray(i, i + 32766))
  return btoa(text)
}`)

let ofBase64: string => bytes = %raw(`text => Uint8Array.from(atob(text), one => one.charCodeAt(0))`)
