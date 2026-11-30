// The ink: a stroke's raw points, and how they turn into curves. Everything
// here is pure: the same points and settings give the same path, on the pad
// and on a server that renders a page.
//
// While the pen writes, each window of points behind the pen is fitted once
// into curves, and a fitted curve never changes (`freezes`). Each stroke is
// fitted once. `fit` is the whole-stroke fit the lab compares: its corners
// are found and kept sharp (ShortStraw, Wolin et al. 2008), and smooth cubic
// Béziers are fitted between them (Schneider, "An Algorithm for
// Automatically Fitting Digitized Curves", 1990).

/** A well of the tray. A color is "#rrggbbaa", or "text" for the text color
 * of the theme. A well with a width holds a brush: its opacity is 1 when it
 * gives none. */
type well = {color?: string, width?: float, opacity?: float, pressure?: bool, drop?: string}

/** A place in the window, in CSS pixels. */
type place = {x: float, y: float}

/** Altitude and azimuth, in radians, exist only when a brush asks for tilt. */
type point = {x: float, y: float, p: float, t?: float, altitude?: float, azimuth?: float}

type settings = {
  /** The tolerance of the fit, as a part of the stroke's diagonal. */
  smoothing: float,
  /** A turn sharper than this, in degrees, is a corner. */
  corners: float,
  /** The line's width, in pad units, at full pressure. */
  width: float,
  /** The opacity a new stroke takes, from 0.1 to 1. */
  opacity: float,
  /** The width follows the pressure. */
  pressure: bool,
  /** The pressure of a hand that draws the pen's width. */
  normal: float,
  /** One of maia's themes. */
  theme: string,
  /** How the line is drawn: "exact" as the pen went, or "window": fitted
   * a window at a time behind the pen. */
  mode: string,
  /** The window's tolerance, in pad units. */
  tolerance: float,
  /** The window's length, in raw points. */
  window: float,
  /** The 1€ filter: its cutoff at rest, in Hz, and how fast it opens with
   * the speed. */
  cutoff: float,
  beta: float,
  /** A ring shows the values that do not fit sRGB. */
  gaps: bool,
  /** The hand that holds the pen: "right" or "left". */
  hand: string,
  /** The eraser's width, in pad units. */
  eraser: float,
  /** "ink", "paint" or "eraser". */
  tool: string,
  /** The pen's color: "text" for the text color of the theme, "teacher:2"
   * for a place of the Teacher colors, or "#rrggbbaa". */
  color: string,
  /** What changes the color of a well: "R" for the rings, "P" for All
   * colors, "T" for the fixed Teacher colors, "B" for the rings with a
   * board of paint above the wells. */
  picker: string,
  /** What the brush has after a stroke on wet paper: "keep", "clean" or
   * "refill". */
  drop: string,
  /** "strokes" or "wet". */
  paper: string,
}

let defaults = {
  smoothing: 0.02,
  corners: 45.,
  width: 1.2,
  opacity: 1.,
  pressure: false,
  normal: 0.1,
  theme: "paper",
  mode: "window",
  tolerance: 1.,
  window: 12.,
  cutoff: 1.,
  beta: 0.02,
  gaps: false,
  hand: "right",
  eraser: 12.,
  tool: "ink",
  color: "text",
  picker: "R",
  drop: "refill",
  paper: "strokes",
}

/** What gives a stroke its color. A cell is a place of a palette, by name:
 * the order of the palettes can change. Colors are "#rrggbbaa". */
type ink =
  | Cell({palette: string, place: int, light: string, dark: string})
  | Plain(string)
  | Lane({lane: int, light: string, dark: string})

/** The two theme lanes in each theme, as "#rrggbbaa", and the lane a stroke
 * takes with no color chosen. */
let text = (
  Color.hex({l: 0.18, c: 0., h: 0.}),
  Color.hex({l: 0.93, c: 0., h: 0.}),
)
let accent = Color.hex({l: 0.534, c: 0.097, h: 224.})
/** The ink of the text color: it follows the theme. */
let textInk = {
  let (light, dark) = text
  Lane({lane: 0, light, dark})
}

/** A color's alpha, from its "#rrggbbaa". */
let alphaOfColor = (color: string) =>
  color->String.length == 9 ? Int.toFloat(Color.channel(color, 7)) /. 255. : 1.

/** The color with its alpha multiplied by this opacity. */
let fadedColor = (color: string, opacity: float) =>
  if color->String.length != 9 || opacity == 1. {
    color
  } else {
    let byte = Math.round(alphaOfColor(color) *. opacity *. 255.)->Float.toInt->Int.toString(~radix=16)
    `${color->String.slice(~start=0, ~end=7)}${byte->String.length == 1 ? "0" ++ byte : byte}`
  }

/** A color without its alpha: the ink's opacity is laid over a whole stroke. */
let opaque = (color: string) => color->String.length == 9 ? color->String.slice(~start=0, ~end=7) : color

let faded = (ink: ink, opacity: float) =>
  switch ink {
  | Cell(cell) => Cell({...cell, light: fadedColor(cell.light, opacity), dark: fadedColor(cell.dark, opacity)})
  | Plain(color) => Plain(fadedColor(color, opacity))
  | Lane(lane) => Lane({...lane, light: fadedColor(lane.light, opacity), dark: fadedColor(lane.dark, opacity)})
  }

/** The ink with this opacity in place of its own. */
let withOpacity = (ink: ink, opacity: float) => {
  let solid = color => `${opaque(color)}ff`
  switch ink {
  | Cell(cell) => Cell({...cell, light: solid(cell.light), dark: solid(cell.dark)})
  | Plain(color) => Plain(solid(color))
  | Lane(lane) => Lane({...lane, light: solid(lane.light), dark: solid(lane.dark)})
  }->faded(opacity)
}

/** The five Teacher colors the page gives, as "#rrggbbaa"; empty when it
 * gives none. */
type tokens = {main: string, green: string, purple: string, orange: string, contrast: string}
let noTokens = {main: "", green: "", purple: "", orange: "", contrast: ""}

/** The page's color for a place of a palette, or empty. */
let tokenOf = (palette: string, place: int, tokens: tokens) =>
  switch (palette, place) {
  | ("Teacher", 0) => tokens.main
  | ("Teacher", 1) => tokens.green
  | ("Teacher", 2) => tokens.purple
  | ("Teacher", 3) => tokens.orange
  | ("Teacher", 4) => tokens.contrast
  | _ => ""
  }

/** The color an ink shows on this theme, as "#rrggbbaa". */
let shown = (ink: ink, ~theme: string, ~tokens=noTokens) => {
  let stored = (light, dark) => theme == "dark" ? dark : light
  switch ink {
  | Plain(color) => color
  | Lane({light, dark}) => stored(light, dark)
  | Cell({palette, place, light, dark}) =>
    switch tokenOf(palette, place, tokens) {
    | "" => stored(light, dark)
    | token => token
    }
  }
}

/** The alpha an ink shows on this theme. */
let alphaOf = (ink: ink, ~theme: string) => alphaOfColor(shown(ink, ~theme))

/** One cut of a paint area: a stretch the eraser went along, and its width. */
type cut = {a: point, b: point, width: float}

/** The ways to draw the ink, to compare in the lab. */
let modes = ["exact", "window", "lift", "filter"]

let themes = ["paper", "solarized", "midnight", "synthwave84"]

let hex = (text: string) => RegExp.fromString("^#[0-9a-fA-F]{8}$")->RegExp.test(text)
let rgb = (text: string) => RegExp.fromString("^#[0-9a-fA-F]{6}$")->RegExp.test(text)

/** A color the page gives, as "#rrggbbaa". Any other form counts as none. */
let readToken = (text: string) => rgb(text) ? `${text}ff` : hex(text) ? text : ""

let readEraser = (value: JSON.t) =>
  switch value {
  | JSON.Number(width) if width > 0. => width
  | _ => defaults.eraser
  }

/** A saved eraser reads as the pen: a reload ends the eraser. */
let readTool = (value: JSON.t) =>
  switch value {
  | JSON.String("paint") => "paint"
  | _ => defaults.tool
  }

/** The tolerance never goes under or over these, in pad units. */
let finest = 0.3
let coarsest = 3.

/** A stroke smaller than this is a dot. */
let dot = 1.5

// Vectors.

let add = (a: point, b: point) => {x: a.x +. b.x, y: a.y +. b.y, p: a.p}
let sub = (a: point, b: point) => {x: a.x -. b.x, y: a.y -. b.y, p: a.p}
let scale = (a: point, k: float) => {x: a.x *. k, y: a.y *. k, p: a.p}
let dot_ = (a: point, b: point) => a.x *. b.x +. a.y *. b.y
let length = (a: point) => Math.hypot(a.x, a.y)
let distance = (a: point, b: point) => Math.hypot(a.x -. b.x, a.y -. b.y)
let unit = (a: point) => {
  let l = length(a)
  l == 0. ? {x: 0., y: 0., p: a.p} : scale(a, 1. /. l)
}
let mid = (a: point, b: point) => {x: (a.x +. b.x) /. 2., y: (a.y +. b.y) /. 2., p: (a.p +. b.p) /. 2.}
let clamp = (value, low, high) => Math.max(low, Math.min(high, value))

/** The distance from a point to the segment from a to b. */
let toSegment = (point: point, a: point, b: point) => {
  let ab = sub(b, a)
  let l = dot_(ab, ab)
  if l == 0. {
    distance(point, a)
  } else {
    let t = clamp(dot_(sub(point, a), ab) /. l, 0., 1.)
    distance(point, add(a, scale(ab, t)))
  }
}

// Numbers in a path.

let number = value => (Math.round(value *. 100.) /. 100.)->Float.toString
let at = (point: point) => `${number(point.x)} ${number(point.y)}`

// The box and the size of a stroke.

type bounds = {left: float, top: float, right: float, bottom: float}

let bounds = (points: array<point>) =>
  points->Array.reduce(
    {
      left: Float.Constants.positiveInfinity,
      top: Float.Constants.positiveInfinity,
      right: Float.Constants.negativeInfinity,
      bottom: Float.Constants.negativeInfinity,
    },
    (box, point) => {
      left: Math.min(box.left, point.x),
      top: Math.min(box.top, point.y),
      right: Math.max(box.right, point.x),
      bottom: Math.max(box.bottom, point.y),
    },
  )

let size = (points: array<point>) =>
  switch points {
  | [] => 0.
  | _ => {
      let box = bounds(points)
      Math.hypot(box.right -. box.left, box.bottom -. box.top)
    }
  }

/** The two boxes are within `margin` of each other. */
let near = (a: bounds, b: bounds, margin: float) =>
  a.left -. margin <= b.right &&
  b.left -. margin <= a.right &&
  a.top -. margin <= b.bottom &&
  b.top -. margin <= a.bottom

/** The distance from a point to the line through the raw points. */
let reach = (points: array<point>, point: point) =>
  switch points {
  | [] => Float.Constants.positiveInfinity
  | [one] => distance(one, point)
  | _ =>
    points
    ->Array.mapWithIndex((a, index) =>
      index == 0 ? Float.Constants.positiveInfinity : toSegment(point, points->Array.getUnsafe(index - 1), a)
    )
    ->Array.reduce(Float.Constants.positiveInfinity, Math.min)
  }

// The width.

// The curve of Anna's pressure trial of 2026-11-15, on the Pen page: the
// width is the pen's at the normal pressure, and a power of the pressure on
// both sides, from a sixteenth to four times. The normal is a setting: Anna
// finds hers on the trial page. See DECISIONS.md, 2026-11-23.

let power = 1.7
let lightest = 1. /. 16.
let hardest = 4.

/** A width where the pen pressed with `pressure`, for a hand whose normal
 * pressure is `normal`. */
let pressed = (width, pressure: float, ~normal) =>
  width *. clamp(Math.pow(pressure /. normal, ~exp=power), lightest, hardest)

/** The ms that the pressure takes to follow the pen: a hand trembles faster. */
let calm = 120.

/** Safari gives a pen one value for the first 12 to 30 ms of a contact. */
let placeholder = 50.

/** The pressure that each raw point draws with. A first value that stays
 * for the first ms of the contact takes the next value. Then the pressure
 * follows the pen slowly. A point with no time keeps its own pressure. */
let felt = (raw: array<point>) => {
  let values = raw->Array.map(point => point.p)
  switch raw[0] {
  | Some({p: first, t: start}) => {
      let index = raw->Array.findIndex(point => point.p != first)
      switch raw[index] {
      | Some({p, t}) if index > 0 && t -. start <= placeholder =>
        for one in 0 to index - 1 {
          values->Array.setUnsafe(one, p)
        }
      | _ => ()
      }
    }
  | _ => ()
  }
  for index in 1 to values->Array.length - 1 {
    switch ((raw->Array.getUnsafe(index - 1)).t, (raw->Array.getUnsafe(index)).t) {
    | (Some(before), Some(now)) => {
        let last = values->Array.getUnsafe(index - 1)
        let k = 1. -. Math.exp(-.Math.max(0., now -. before) /. calm)
        values->Array.setUnsafe(index, last +. (values->Array.getUnsafe(index) -. last) *. k)
      }
    | _ => ()
    }
  }
  values
}

/** The line's width where the pen pressed with `pressure`. */
let width = (settings: settings, pressure: float) =>
  settings.pressure ? pressed(settings.width, pressure, ~normal=settings.normal) : settings.width

/** The tolerance of the fit for these raw points. */
let tolerance = (raw: array<point>, settings: settings) =>
  clamp(settings.smoothing *. size(raw), finest, coarsest)

// While the pen writes.

/** The line while the pen writes. It goes through the midpoints of the raw
 * points, with each raw point as a control: a new point changes only the
 * last piece, so a drawn part never moves. It ends at the pen. */
let live = (raw: array<point>) => {
  let count = raw->Array.length
  switch raw {
  | [] => ""
  | [one] => `M${at(one)}l0.01 0`
  | _ => {
      let get = Array.getUnsafe(raw, ...)
      let curves =
        Array.fromInitializer(~length=count - 2, index => {
          let control = get(index + 1)
          `Q${at(control)} ${at(mid(control, get(index + 2)))}`
        })->Array.join("")
      `M${at(get(0))}L${at(mid(get(0), get(1)))}${curves}L${at(get(count - 1))}`
    }
  }
}

// When the pen lifts: resample.

/** Points at a regular distance along the line, with the pressure between
 * the raw points; the first and the last raw points stay. */
let resample = (raw: array<point>, spacing: float) =>
  switch raw {
  | [] | [_] => raw
  | _ => {
      let out = [raw->Array.getUnsafe(0)]
      let left = ref(spacing)
      for index in 1 to raw->Array.length - 1 {
        let a = ref(raw->Array.getUnsafe(index - 1))
        let b = raw->Array.getUnsafe(index)
        let segment = ref(distance(a.contents, b))
        while segment.contents >= left.contents && segment.contents > 0. {
          let t = left.contents /. segment.contents
          let next = {
            x: a.contents.x +. (b.x -. a.contents.x) *. t,
            y: a.contents.y +. (b.y -. a.contents.y) *. t,
            p: a.contents.p +. (b.p -. a.contents.p) *. t,
          }
          out->Array.push(next)
          a := next
          segment := distance(next, b)
          left := spacing
        }
        left := left.contents -. segment.contents
      }
      let last = raw->Array.getUnsafe(raw->Array.length - 1)
      switch out->Array.at(-1) {
      | Some(end) if distance(end, last) < spacing *. 0.25 => out->Array.setUnsafe(out->Array.length - 1, last)
      | _ => out->Array.push(last)
      }
      out
    }
  }

// The corners.

/** The turn at point i, in degrees, from the points w before to w after. */
let turn = (points: array<point>, index, w) => {
  let count = points->Array.length
  let before = points->Array.getUnsafe(Math.Int.max(0, index - w))
  let here = points->Array.getUnsafe(index)
  let after = points->Array.getUnsafe(Math.Int.min(count - 1, index + w))
  let a = unit(sub(here, before))
  let b = unit(sub(after, here))
  Math.acos(clamp(dot_(a, b), -1., 1.)) *. 180. /. Math.Constants.pi
}

let straw = 3

/** The points, each the mean of itself and its two neighbours on each
 * side: for finding the corners only, so a tremor does not make one. */
let calm = (points: array<point>) => {
  let count = points->Array.length
  points->Array.mapWithIndex((point, index) => {
    let from = Math.Int.max(0, index - 2)
    let to = Math.Int.min(count - 1, index + 2)
    let sum = ref({x: 0., y: 0., p: point.p})
    for one in from to to {
      sum := add(sum.contents, points->Array.getUnsafe(one))
    }
    scale(sum.contents, 1. /. Int.toFloat(to - from + 1))
  })
}

/** The indices of the corners of resampled points, the ends included.
 * The straw at i is the distance from i−3 to i+3: short where the line
 * folds. A corner is a local minimum of the straw under 95% of the median,
 * where the line turns more than `angle` degrees, measured over twice the
 * straw: a tremor turns over a few points only. */
let corners = (raw: array<point>, angle: float) => {
  let points = calm(raw)
  let count = points->Array.length
  if count < 2 * straw + 1 {
    [0, count - 1]
  } else {
    let straws = Array.fromInitializer(~length=count, index =>
      index < straw || index >= count - straw
        ? Float.Constants.positiveInfinity
        : distance(points->Array.getUnsafe(index - straw), points->Array.getUnsafe(index + straw))
    )
    let sorted =
      straws->Array.filter(value => value != Float.Constants.positiveInfinity)->Array.toSorted(Float.compare)
    let median = sorted->Array.getUnsafe(sorted->Array.length / 2)
    let threshold = median *. 0.95
    // Each local minimum of the straw under the threshold, where the line
    // turns enough, is a candidate; of candidates closer than two straws,
    // the sharpest turn stays.
    let found = [0]
    let sharpest = ref(0.)
    for index in straw to count - straw - 1 {
      let here = straws->Array.getUnsafe(index)
      let lowest = ref(true)
      for other in Math.Int.max(straw, index - straw) to Math.Int.min(count - straw - 1, index + straw) {
        if straws->Array.getUnsafe(other) < here {
          lowest := false
        }
      }
      let turned = turn(points, index, 2 * straw)
      if here < threshold && lowest.contents && turned > angle {
        switch found->Array.at(-1) {
        | Some(last) if last > 0 && index - last < 2 * straw =>
          if turned > sharpest.contents {
            found->Array.setUnsafe(found->Array.length - 1, index)
            sharpest := turned
          }
        | _ => {
            found->Array.push(index)
            sharpest := turned
          }
        }
      }
    }
    found->Array.push(count - 1)
    found
  }
}

// The fit.

/** A cubic Bézier, and the resampled points it stands for. */
type cubic = {p0: point, c1: point, c2: point, p3: point, from: int, to: int}

let bezier = (c: cubic, t: float) => {
  let u = 1. -. t
  let a = u *. u *. u
  let b = 3. *. u *. u *. t
  let d = 3. *. u *. t *. t
  let e = t *. t *. t
  {
    x: a *. c.p0.x +. b *. c.c1.x +. d *. c.c2.x +. e *. c.p3.x,
    y: a *. c.p0.y +. b *. c.c1.y +. d *. c.c2.y +. e *. c.p3.y,
    p: 1.,
  }
}

/** The first derivative of the curve at t. */
let tangentAt = (c: cubic, t: float) => {
  let u = 1. -. t
  add(
    add(scale(sub(c.c1, c.p0), 3. *. u *. u), scale(sub(c.c2, c.c1), 6. *. u *. t)),
    scale(sub(c.p3, c.c2), 3. *. t *. t),
  )
}

/** The second derivative of the curve at t. */
let bendAt = (c: cubic, t: float) => {
  let u = 1. -. t
  add(
    scale(add(sub(c.c2, scale(c.c1, 2.)), c.p0), 6. *. u),
    scale(add(sub(c.p3, scale(c.c2, 2.)), c.c1), 6. *. t),
  )
}

/** Each point's place on the curve, from 0 to 1, by the length before it. */
let chords = (points: array<point>, first, last) => {
  let u = [0.]
  for index in first + 1 to last {
    u->Array.push(u->Array.getUnsafe(index - first - 1) +. distance(points->Array.getUnsafe(index), points->Array.getUnsafe(index - 1)))
  }
  let total = u->Array.getUnsafe(last - first)
  total == 0. ? u : u->Array.map(value => value /. total)
}

/** The cubic from `first` to `last` with these end tangents, whose two
 * arm lengths fit the points best (least squares). */
let generate = (points: array<point>, first, last, u: array<float>, left: point, right: point) => {
  let p0 = points->Array.getUnsafe(first)
  let p3 = points->Array.getUnsafe(last)
  let c00 = ref(0.)
  let c01 = ref(0.)
  let c11 = ref(0.)
  let x0 = ref(0.)
  let x1 = ref(0.)
  for index in 0 to last - first {
    let t = u->Array.getUnsafe(index)
    let w = 1. -. t
    let b0 = w *. w *. w
    let b1 = 3. *. w *. w *. t
    let b2 = 3. *. w *. t *. t
    let b3 = t *. t *. t
    let a1 = scale(left, b1)
    let a2 = scale(right, b2)
    c00 := c00.contents +. dot_(a1, a1)
    c01 := c01.contents +. dot_(a1, a2)
    c11 := c11.contents +. dot_(a2, a2)
    let rest = sub(points->Array.getUnsafe(first + index), add(scale(p0, b0 +. b1), scale(p3, b2 +. b3)))
    x0 := x0.contents +. dot_(a1, rest)
    x1 := x1.contents +. dot_(a2, rest)
  }
  let det = c00.contents *. c11.contents -. c01.contents *. c01.contents
  let chord = distance(p0, p3)
  let (alpha, beta) =
    Math.abs(det) < 1e-12
      ? (chord /. 3., chord /. 3.)
      : (
          (x0.contents *. c11.contents -. x1.contents *. c01.contents) /. det,
          (c00.contents *. x1.contents -. c01.contents *. x0.contents) /. det,
        )
  // Arms too short, backwards or too long: the usual guess, a third of the
  // chord. A long arm makes a loop between two points that the error does
  // not see.
  let small = 1e-6 *. chord
  let (alpha, beta) =
    alpha < small || beta < small || alpha > chord || beta > chord
      ? (chord /. 3., chord /. 3.)
      : (alpha, beta)
  {p0, c1: add(p0, scale(left, alpha)), c2: add(p3, scale(right, beta)), p3, from: first, to: last}
}

/** The farthest point from the curve, and how far it is. */
let worst = (points: array<point>, first, last, u: array<float>, c: cubic) => {
  let far = ref(0.)
  let split = ref((first + last) / 2)
  for index in first + 1 to last - 1 {
    let gap = distance(bezier(c, u->Array.getUnsafe(index - first)), points->Array.getUnsafe(index))
    if gap > far.contents {
      far := gap
      split := index
    }
  }
  (far.contents, split.contents)
}

/** Better places on the curve, by one step of Newton–Raphson. */
let reparameterize = (points: array<point>, first, u: array<float>, c: cubic) =>
  u->Array.mapWithIndex((t, index) => {
    let gap = sub(bezier(c, t), points->Array.getUnsafe(first + index))
    let d1 = tangentAt(c, t)
    let d2 = bendAt(c, t)
    let denominator = dot_(d1, d1) +. dot_(gap, d2)
    denominator == 0. ? t : clamp(t -. dot_(gap, d1) /. denominator, 0., 1.)
  })

/** The tangent leaving `index` toward the point `toward`. */
let direction = (points: array<point>, index, toward) => {
  let other = points->Array.getUnsafe(toward)
  unit(sub(other, points->Array.getUnsafe(index)))
}

/** Fits the points from `first` to `last` within `error`: one cubic, or
 * two halves cut at the worst point, which share a tangent there. */
let rec fits = (points: array<point>, first, last, left: point, right: point, error, out: array<cubic>) => {
  let p0 = points->Array.getUnsafe(first)
  let p3 = points->Array.getUnsafe(last)
  if last - first == 1 {
    let arm = distance(p0, p3) /. 3.
    out->Array.push({p0, c1: add(p0, scale(left, arm)), c2: add(p3, scale(right, arm)), p3, from: first, to: last})
  } else {
    let u = ref(chords(points, first, last))
    let curve = ref(generate(points, first, last, u.contents, left, right))
    let (far, split) = worst(points, first, last, u.contents, curve.contents)
    let far = ref(far)
    let split = ref(split)
    let tries = ref(0)
    while far.contents >= error && far.contents < error *. 4. && tries.contents < 4 {
      u := reparameterize(points, first, u.contents, curve.contents)
      curve := generate(points, first, last, u.contents, left, right)
      let (gap, at) = worst(points, first, last, u.contents, curve.contents)
      far := gap
      split := at
      tries := tries.contents + 1
    }
    if far.contents < error {
      out->Array.push(curve.contents)
    } else {
      let cut = split.contents
      let centre = unit(
        sub(
          points->Array.getUnsafe(Math.Int.max(first, cut - 1)),
          points->Array.getUnsafe(Math.Int.min(last, cut + 1)),
        ),
      )
      fits(points, first, cut, left, centre, error, out)
      fits(points, cut, last, scale(centre, -1.), right, error, out)
    }
  }
}

/** The stroke as it is drawn once the pen lifted. */
type fitted =
  | Dot(point)
  | Curves({points: array<point>, curves: array<cubic>, corners: array<int>})

/** Fits the raw points: resampled, cut at the corners, each piece fitted
 * with its own end tangents, so a corner stays sharp. */
let fit = (raw: array<point>, settings: settings) =>
  switch raw {
  | [] => Dot({x: 0., y: 0., p: 1.})
  | _ if size(raw) < dot => Dot(raw->Array.getUnsafe(0))
  | _ => {
      let error = tolerance(raw, settings)
      let points = resample(raw, Math.max(0.25, error *. 0.75))
      let corners = corners(points, settings.corners)
      let curves = []
      let last = points->Array.length - 1
      corners->Array.forEachWithIndex((first, index) =>
        switch corners->Array.get(index + 1) {
        | Some(next) if next > first => {
            // The end tangents come from a fifth of the piece, at least
            // three points: a tremor near the end does not bend the curve.
            let reach = Math.Int.max(3, (next - first) / 5)
            let left = direction(points, first, Math.Int.min(next, first + reach))
            let right = direction(points, next, Math.Int.max(first, next - reach))
            fits(points, first, next, left, right, error, curves)
          }
        | _ => ()
        }
      )
      ignore(last)
      Curves({points, curves, corners})
    }
  }

/** The fitted line as an SVG path, drawn with one width. */
let path = (fitted: fitted) =>
  switch fitted {
  | Dot(one) => `M${at(one)}l0.01 0`
  | Curves({curves}) =>
    switch curves->Array.get(0) {
    | None => ""
    | Some(first) =>
      `M${at(first.p0)}${curves->Array.map(c => `C${at(c.c1)} ${at(c.c2)} ${at(c.p3)}`)->Array.join("")}`
    }
  }

/** Points along the fitted line, eight on each curve, with the pressure of
 * the resampled points they stand for, smoothed. */
let samples = (fitted: fitted) =>
  switch fitted {
  | Dot(one) => [one]
  | Curves({points, curves}) => {
      let count = points->Array.length
      let pressure = Array.fromInitializer(~length=count, index => {
        let from = Math.Int.max(0, index - 2)
        let to = Math.Int.min(count - 1, index + 2)
        let sum = ref(0.)
        for one in from to to {
          sum := sum.contents +. (points->Array.getUnsafe(one)).p
        }
        sum.contents /. Int.toFloat(to - from + 1)
      })
      let at = (c: cubic, t) => {
        let place = Int.toFloat(c.from) +. t *. Int.toFloat(c.to - c.from)
        let low = Math.Int.min(count - 1, Float.toInt(place))
        let high = Math.Int.min(count - 1, low + 1)
        let k = place -. Int.toFloat(low)
        {
          ...bezier(c, t),
          p: pressure->Array.getUnsafe(low) +. (pressure->Array.getUnsafe(high) -. pressure->Array.getUnsafe(low)) *. k,
        }
      }
      let out = curves->Array.flatMap(c => [0., 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875]->Array.map(t => at(c, t)))
      curves->Array.at(-1)->Option.forEach(c => out->Array.push(at(c, 1.)))
      out
    }
  }

/** The outline of the fitted line, filled: its width follows the pressure,
 * with a round cap at each end. */
let outline = (fitted: fitted, settings: settings) => {
  let samples = samples(fitted)
  let count = samples->Array.length
  let half = (point: point) => Math.max(0.15, width(settings, point.p) /. 2.)
  switch count {
  | 0 => ""
  | 1 => {
      let one = samples->Array.getUnsafe(0)
      let r = number(half(one))
      `M${number(one.x -. half(one))} ${number(one.y)}a${r} ${r} 0 1 0 ${number(
          2. *. half(one),
        )} 0a${r} ${r} 0 1 0 ${number(-2. *. half(one))} 0Z`
    }
  | _ => {
      let get = index => samples->Array.getUnsafe(Math.Int.max(0, Math.Int.min(count - 1, index)))
      let sides = samples->Array.mapWithIndex((point, index) => {
        let normal = unit(sub(get(index + 1), get(index - 1)))
        let r = half(point)
        let n = {x: -.normal.y *. r, y: normal.x *. r, p: point.p}
        (add(point, n), sub(point, n))
      })
      let left = sides->Array.map(((left, _)) => left)
      let right = sides->Array.map(((_, right)) => right)->Array.toReversed
      let cap = (point, to) => {
        let r = number(half(point))
        `A${r} ${r} 0 0 1 ${at(to)}`
      }
      let lines = list => list->Array.map(point => `L${at(point)}`)->Array.join("")
      `M${at(left->Array.getUnsafe(0))}${lines(left)}${cap(
          samples->Array.getUnsafe(count - 1),
          right->Array.getUnsafe(0),
        )}${lines(right)}${cap(samples->Array.getUnsafe(0), left->Array.getUnsafe(0))}Z`
    }
  }
}

/** The corners of the fitted line, as points. */
let cornerPoints = (fitted: fitted) =>
  switch fitted {
  | Dot(_) => []
  | Curves({points, corners}) =>
    corners
    ->Array.filterWithIndex((_, index) => index > 0 && index < corners->Array.length - 1)
    ->Array.map(index => points->Array.getUnsafe(index))
  }

// A window at a time (as in Concepts): the raw points behind the pen are
// fitted a window at a time, and a fitted part is frozen: the start never
// moves. Each part starts with the end tangent of the part before it, so
// the joins are smooth and the line is one long curve.

/** The frozen curves and where the unfitted tail starts. The freezer stays
 * with the stroke while the pen writes: a new point costs no more than the
 * last window. */
type freezer = {
  curves: array<cubic>,
  mutable tail: int,
  mutable left: option<point>,
}

let freezer = () => {curves: [], tail: 0, left: None}

/** Freezes every window whose three next points exist, because they give
 * its end tangent: the tail not yet fitted is at most a window and three
 * points long. When the pen lifted, the tail is fitted too. */
let freezes = (state: freezer, raw: array<point>, settings: settings, ~lifted: bool) => {
  let count = raw->Array.length
  let window = Math.Int.max(4, settings.window->Float.toInt)
  let error = Math.max(0.05, settings.tolerance)
  let get = index => raw->Array.getUnsafe(Math.Int.max(0, Math.Int.min(count - 1, index)))
  // A tangent from the means of a quarter window of points on each side:
  // a tremor of one point does not turn it.
  let reach = Math.Int.max(2, window / 4)
  let mean = (from, to) => {
    let sum = ref({x: 0., y: 0., p: 1.})
    for index in from to to {
      sum := add(sum.contents, get(index))
    }
    scale(sum.contents, 1. /. Int.toFloat(to - from + 1))
  }
  while state.tail + window + reach <= count - 1 {
    let first = state.tail
    let last = first + window
    let start = state.left->Option.getOr(unit(sub(mean(first + 1, first + reach), get(first))))
    let back = unit(sub(mean(last - reach, last - 1), mean(last + 1, last + reach)))
    fits(raw, first, last, start, back, error, state.curves)
    state.left = Some(scale(back, -1.))
    state.tail = last
  }
  if lifted && count - 1 - state.tail >= 1 {
    let first = state.tail
    let start =
      state.left->Option.getOr(unit(sub(mean(first + 1, Math.Int.min(count - 1, first + reach)), get(first))))
    let back = unit(sub(mean(Math.Int.max(first, count - 1 - reach), count - 2), get(count - 1)))
    fits(raw, first, count - 1, start, back, error, state.curves)
    state.tail = count - 1
  }
}

/** The frozen curves, and the raw point where the unfitted tail starts. */
let stream = (raw: array<point>, settings: settings, ~lifted: bool) => {
  let state = freezer()
  freezes(state, raw, settings, ~lifted)
  (state.curves, state.tail)
}

/** The line drawn a window at a time: the frozen curves, then the tail as
 * the pen went. */
let streamed = (raw: array<point>, settings: settings, ~lifted: bool) => {
  let (curves, tail) = stream(raw, settings, ~lifted)
  switch curves->Array.get(0) {
  | None => live(raw)
  | Some(first) => {
      let frozen = `M${at(first.p0)}${curves->Array.map(c => `C${at(c.c1)} ${at(c.c2)} ${at(c.p3)}`)->Array.join("")}`
      if tail >= raw->Array.length - 1 {
        frozen
      } else {
        // The tail's own path, without its first move: it starts where the
        // frozen curves end.
        let rest = raw->Array.slice(~start=tail)->live
        let after = rest->String.indexOf("L")
        frozen ++ (after < 0 ? "" : rest->String.slice(~start=after))
      }
    }
  }
}

// Exact while the pen writes, then one fit of the whole stroke when it
// lifts: one long smooth curve, its joins sharing their tangents.

let lift = (raw: array<point>, settings: settings, ~lifted: bool) => {
  let count = raw->Array.length
  if !lifted || count < 3 {
    live(raw)
  } else {
    let get = index => raw->Array.getUnsafe(Math.Int.max(0, Math.Int.min(count - 1, index)))
    let reach = Math.Int.max(2, Math.Int.min(8, count / 8))
    let curves = []
    fits(
      raw,
      0,
      count - 1,
      unit(sub(get(reach), get(0))),
      unit(sub(get(count - 1 - reach), get(count - 1))),
      Math.max(0.05, settings.tolerance),
      curves,
    )
    switch curves->Array.get(0) {
    | None => live(raw)
    | Some(first) => `M${at(first.p0)}${curves->Array.map(c => `C${at(c.c1)} ${at(c.c2)} ${at(c.p3)}`)->Array.join("")}`
    }
  }
}

// The 1€ filter (Casiez, Roussel, Vogel, CHI 2012): a low-pass filter whose
// cutoff opens with the speed. At rest it removes the tremor; fast, it
// follows the pen with almost no lag. It reads each point after the one
// before only, so a drawn part never moves. The pen gives about 240 points
// a second.

let rate = 240.

let oneEuro = (raw: array<point>, settings: settings) => {
  let alpha = cutoff => {
    let tau = 1. /. (2. *. Math.Constants.pi *. cutoff)
    1. /. (1. +. tau *. rate)
  }
  let derivative = alpha(1.)
  switch raw->Array.get(0) {
  | None => []
  | Some(first) => {
      let out = [first]
      let speed = ref({x: 0., y: 0., p: 1.})
      for index in 1 to raw->Array.length - 1 {
        let before = out->Array.getUnsafe(index - 1)
        let here = raw->Array.getUnsafe(index)
        let moved = scale(sub(here, before), rate)
        speed := add(speed.contents, scale(sub(moved, speed.contents), derivative))
        let a = alpha(settings.cutoff +. settings.beta *. length(speed.contents))
        out->Array.push({...add(before, scale(sub(here, before), a)), p: here.p})
      }

      // The line ends where the pen lifted.
      out
    }
  }
}

/** The whole stroke as curves, fitted in one go: "lift" once the pen lifted. */
let lifted = (raw: array<point>, settings: settings) => {
  let count = raw->Array.length
  let curves = []
  if count >= 3 {
    let get = index => raw->Array.getUnsafe(Math.Int.max(0, Math.Int.min(count - 1, index)))
    let reach = Math.Int.max(2, Math.Int.min(8, count / 8))
    fits(
      raw,
      0,
      count - 1,
      unit(sub(get(reach), get(0))),
      unit(sub(get(count - 1 - reach), get(count - 1))),
      Math.max(0.05, settings.tolerance),
      curves,
    )
  }
  curves
}

/** What a way keeps of a stroke: points (exact, filter), or curves and
 * the raw tail not fitted yet (window, lift). */
type kept = Points(array<point>) | Fitted(array<cubic>, array<point>)

let kept = (raw: array<point>, settings: settings, ~lifted as done: bool) =>
  switch settings.mode {
  | "window" => {
      let (curves, tail) = stream(raw, settings, ~lifted=done)
      Fitted(curves, raw->Array.slice(~start=tail))
    }
  | "lift" => done && raw->Array.length >= 3 ? Fitted(lifted(raw, settings), []) : Points(raw)
  | "filter" => Points(oneEuro(raw, settings))
  | _ => Points(raw)
  }

/** The line as the settings draw it, while the pen writes or once it
 * lifted. */
let drawn = (raw: array<point>, settings: settings, ~lifted: bool) =>
  switch settings.mode {
  | "window" => streamed(raw, settings, ~lifted)
  | "lift" => lift(raw, settings, ~lifted)
  | "filter" => raw->oneEuro(settings)->live
  | _ => live(raw)
  }

// What the file keeps of a stroke.

/** A stroke as the file keeps it: one dot, curves, or straight pieces. */
type line =
  | Single(point)
  | Bezier(array<cubic>)
  | Straight(array<point>)

let spread = (box: bounds, point: point) => {
  left: Math.min(box.left, point.x),
  top: Math.min(box.top, point.y),
  right: Math.max(box.right, point.x),
  bottom: Math.max(box.bottom, point.y),
}

let empty = {
  left: Float.Constants.positiveInfinity,
  top: Float.Constants.positiveInfinity,
  right: Float.Constants.negativeInfinity,
  bottom: Float.Constants.negativeInfinity,
}

/** The box of a line: its control points bound its curves. */
let lineBox = (line: line) =>
  switch line {
  | Single(one) => spread(empty, one)
  | Straight(points) => points->Array.reduce(empty, spread)
  | Bezier(curves) =>
    curves->Array.reduce(empty, (box, c) => box->spread(c.p0)->spread(c.c1)->spread(c.c2)->spread(c.p3))
  }

/** How the finger moves or resizes strokes: a point goes to `anchor + (point
 * - anchor) * k + offset`, in pad units. */
type shift = {offset: place, anchor: place, k: float}

let noShift = {offset: {x: 0., y: 0.}, anchor: {x: 0., y: 0.}, k: 1.}

let shifted = (point: point, shift: shift) => {
  ...point,
  x: shift.anchor.x +. (point.x -. shift.anchor.x) *. shift.k +. shift.offset.x,
  y: shift.anchor.y +. (point.y -. shift.anchor.y) *. shift.k +. shift.offset.y,
}

/** A shift moves a Bézier curve exactly when it moves its control points. */
let shiftedLine = (line: line, shift: shift) =>
  switch line {
  | Single(one) => Single(shifted(one, shift))
  | Straight(points) => Straight(points->Array.map(point => shifted(point, shift)))
  | Bezier(curves) =>
    Bezier(
      curves->Array.map(c => {
        ...c,
        p0: shifted(c.p0, shift),
        c1: shifted(c.c1, shift),
        c2: shifted(c.c2, shift),
        p3: shifted(c.p3, shift),
      }),
    )
  }

let shiftedBox = (box: bounds, shift: shift) => {
  let at = (x, y) => shifted({x, y, p: 0.}, shift)
  let first = at(box.left, box.top)
  let last = at(box.right, box.bottom)
  {left: first.x, top: first.y, right: last.x, bottom: last.y}
}

/** The line as an SVG path. A single point and a two-point straight line of
 * one spot draw a round dot, with a tiny length. */
let pathOf = (line: line) =>
  switch line {
  | Single(one) => `M${at(one)}l0.01 0`
  | Straight(points) =>
    switch points->Array.get(0) {
    | None => ""
    | Some(first) =>
      `M${at(first)}${points->Array.slice(~start=1)->Array.map(point => `L${at(point)}`)->Array.join("")}`
    }
  | Bezier(curves) =>
    switch curves->Array.get(0) {
    | None => ""
    | Some(first) =>
      // A pen that came back to its first point fits a curve of no length,
      // and a canvas draws no cap for a path of no length.
      let box = lineBox(line)
      box.right -. box.left < 0.01 && box.bottom -. box.top < 0.01
        ? `M${at(first.p0)}l0.01 0`
        : `M${at(first.p0)}${curves->Array.map(c => `C${at(c.c1)} ${at(c.c2)} ${at(c.p3)}`)->Array.join("")}`
    }
  }

/** A number's interpolation, for the pressure and the time of the points of a
 * cut. */
let between = (a: option<float>, b: option<float>, k) =>
  switch (a, b) {
  | (Some(a), Some(b)) => Some(a +. (b -. a) *. k)
  | _ => None
  }

/** The point at `k` between a and b, with its pressure and time. */
let lerp = (a: point, b: point, k) => {
  x: a.x +. (b.x -. a.x) *. k,
  y: a.y +. (b.y -. a.y) *. k,
  p: a.p +. (b.p -. a.p) *. k,
  t: ?between(a.t, b.t, k),
  altitude: ?between(a.altitude, b.altitude, k),
  azimuth: ?between(a.azimuth, b.azimuth, k),
}

/** Points along the line, for selection and the eraser: every curve at
 * eight places, with the pressure, time and tilt of its ends. */
let along = (line: line) =>
  switch line {
  | Single(one) => [one]
  | Straight(points) => points
  | Bezier(curves) => {
      let places = [0., 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875]
      let out = curves->Array.flatMap(c =>
        places->Array.map(k => {
          let on = bezier(c, k)
          {...lerp(c.p0, c.p3, k), x: on.x, y: on.y}
        })
      )
      curves->Array.at(-1)->Option.forEach(c => out->Array.push(c.p3))
      out
    }
  }
