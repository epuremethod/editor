// A text written in ink: a markdown text with formulas becomes strokes of
// the pen. The host gives the font (see Font), and MathJax lays a formula
// out. The size of a text is the height of its capital letters.
//
// - A line font draws each sign with its lines, as plain strokes: curves
//   through the font's points (see Smooth). MathJax
//   gives each sign of a formula its place and its size, and the font draws
//   it: a letter of a formula is the font's letter, slanted.
// - A fill font draws each sign as one paint area. A formula's signs and
//   bars are MathJax's own paths.

type mathSign = {
  code: int,
  d: string,
  m: Outline.matrix,
  /** The box of the path's points, with y up. */
  box: Outline.box,
  /** The box that the path is cut to: MathJax stretches the sign to it. */
  clip?: Outline.box,
  /** A path of a stretched sign after its first one. */
  extra?: bool,
}
type mathText = {text: string, m: Outline.matrix}
type math = {
  error?: string,
  width: float,
  height: float,
  depth: float,
  signs: array<mathSign>,
  texts: array<mathText>,
  bars: array<Outline.box>,
}
@module("./mathLayout.js") external layout: (string, bool) => math = "layout"

/** Where a sign's drawing comes from. */
type source = Font | MathJax

/** What the pen draws for a sign: lines, or one area that it fills. */
type drawing =
  | Lines(array<array<Outline.point>>)
  | Area(array<Outline.point>)

/** A sign at its place on the sheet, with y down. A letter of a formula in
 * a line font leans; a bar is the bar of a fraction, of a root or over a
 * sign. `line` is the line of the text that holds it, from 0. */
type placed = {
  sign: string,
  source: source,
  slanted: bool,
  bar: bool,
  line: int,
  drawing: drawing,
}
type written = {signs: array<placed>, bases: array<float>, height: float}

/** An outline stays this close to its curves, in pad units. The pen's file
 * keeps a point to an eighth of a unit: a finer outline only adds points. */
let tolerance = 0.05

let chars: string => array<string> = %raw(`text => Array.from(text.normalize("NFC"))`)
let ofCode: int => string = %raw(`code => String.fromCodePoint(code)`)
let codeOf: string => int = %raw(`sign => sign.codePointAt(0)`)

let noDrawing = sign =>
  `The sign ${sign} (U+${codeOf(sign)
    ->Int.toString(~radix=16)
    ->String.toUpperCase
    ->String.padStart(4, "0")}) has no drawing: write it another way.`

/** The points of a sign's drawing. */
let pointsOf = (sign: placed) =>
  switch sign.drawing {
  | Lines(lines) => lines->Array.flat
  | Area(outline) => outline
  }

/** The box of a sign's ink, with y down. */
let boxOf = (sign: placed) => Outline.boxOf(pointsOf(sign))

/** The box of a written text's ink, with y down. */
let inkOf = (written: written) => Outline.boxOf(written.signs->Array.flatMap(pointsOf))

/** A written text moved on the sheet. */
let moved = (written: written, ~dx, ~dy) => {
  let moves = points => points->Array.map(((x, y)) => (x +. dx, y +. dy))
  {
    signs: written.signs->Array.map(sign => {
      ...sign,
      drawing: switch sign.drawing {
      | Lines(lines) => Lines(lines->Array.map(moves))
      | Area(outline) => Area(moves(outline))
      },
    }),
    bases: written.bases->Array.map(base => base +. dy),
    height: written.height,
  }
}

// The text of a line.

/** A capital with an accent goes above the capitals, and a g under the base. */
let ascent = 1.25
let descent = 0.4
let between = 0.45

/** The sign a font draws for a sign of the text: the sign, or a sign like
 * it when the font lacks it. */
let plain = (font: Font.t, sign) =>
  switch font.signs->Dict.get(sign) {
  | Some(_) => sign
  | None =>
    switch sign {
    | "\u00A0" | "\u2009" | "\u202F" => " "
    | "‘" | "’" => "'"
    | "−" => "-"
    | other => other
    }
  }

let missing = (font: Font.t, signs: array<string>) =>
  signs->Array.find(sign => font.signs->Dict.get(plain(font, sign))->Option.isNone)

/** The step from each sign to the next, in the font's units. */
let advances = (font: Font.t, signs: array<string>) =>
  signs->Array.mapWithIndex((sign, k) =>
    (font.signs->Dict.getUnsafe(sign)).w +.
    font.kerning
    ->Option.flatMap(kerning =>
      signs->Array.get(k + 1)->Option.flatMap(next => kerning->Dict.get(sign ++ next))
    )
    ->Option.getOr(0.)
  )

/** A font's sign through a transform, or none for a space. */
let drawn = (font: Font.t, glyph: Font.glyph, ~matrix): option<drawing> =>
  switch font.kind {
  | Line =>
    switch glyph.l->Option.getOr([]) {
    | [] => None
    | lines =>
      Some(
        Lines(
          lines->Array.map(line =>
            Array.fromInitializer(~length=line->Array.length / 2, k =>
              Outline.placed(
                matrix,
                (line->Array.getUnsafe(2 * k), line->Array.getUnsafe(2 * k + 1)),
              )
            )
          ),
        ),
      )
    }
  | Fill =>
    switch Outline.joins(Outline.contours(glyph.d->Option.getOr(""), ~matrix, ~tolerance)) {
    | [] => None
    | outline => Some(Area(outline))
    }
  }

/** A run of the font's signs from (0, 0), in the units of `matrix`, with
 * `scale` of them for a unit of the font. */
let run = (font: Font.t, signs: array<string>, ~matrix, ~scale, ~line) => {
  let steps = advances(font, signs)
  let margin = font.margin->Option.getOr(0.)
  let at = ref(0.)
  signs->Array.filterMapWithIndex((sign, k) => {
    let left = at.contents
    at := left +. steps->Array.getUnsafe(k) *. scale
    let place = [scale, 0., 0., -.scale, left -. margin *. scale, 0.]
    drawn(
      font,
      font.signs->Dict.getUnsafe(sign),
      ~matrix=Outline.times(matrix, place),
    )->Option.map(drawing => {sign, source: Font, slanted: false, bar: false, line, drawing})
  })
}

type item = {
  width: float,
  up: float,
  down: float,
  /** The signs, from the item's left on the base of its line. */
  draws: (~x: float, ~base: float, ~line: int) => array<placed>,
}

let word = (font: Font.t, text, ~size): result<item, string> => {
  let signs = chars(text)
  switch missing(font, signs) {
  | Some(sign) => Error(noDrawing(sign))
  | None => {
      let signs = signs->Array.map(plain(font, _))
      let scale = size /. font.capital
      Ok({
        width: advances(font, signs)->Array.reduce(0., (sum, step) => sum +. step) *. scale,
        up: ascent *. size,
        down: descent *. size,
        draws: (~x, ~base, ~line) =>
          run(font, signs, ~matrix=[1., 0., 0., 1., x, base], ~scale, ~line),
      })
    }
  }
}

// A formula.

/** A capital of MathJax's font, in its units: a formula's capitals are as
 * high as the text's. */
let capital = 683.
let lean = 0.2

/** The sign that a line font draws for a code of MathJax, and whether it
 * leans: a letter of a formula is the plain letter, slanted. */
let lineSign = (code: int): (string, bool) => {
  let from = (first, base) => ofCode(base + code - first)
  if code >= 0x1D434 && code <= 0x1D44D {
    (from(0x1D434, 0x41), true)
  } else if code >= 0x1D44E && code <= 0x1D467 {
    (from(0x1D44E, 0x61), true)
  } else if code >= 0x1D400 && code <= 0x1D419 {
    (from(0x1D400, 0x41), false)
  } else if code >= 0x1D41A && code <= 0x1D433 {
    (from(0x1D41A, 0x61), false)
  } else if code >= 0x1D6E2 && code <= 0x1D6FA {
    (from(0x1D6E2, 0x391), true)
  } else if code >= 0x1D6FC && code <= 0x1D714 {
    (from(0x1D6FC, 0x3B1), false)
  } else {
    switch code {
    | 0x210E => ("h", true)
    | 0x1D716 | 0x3F5 => ("ε", false)
    | 0x1D717 | 0x3D1 => ("ϑ", false)
    | 0x1D719 | 0x3D5 => ("φ", false)
    | 0x1D71A => ("ρ", false)
    | 0x1D71B => ("π", false)
    | 0x2216 => ("∖", false)
    | 0x2223 => ("∣", false)
    | 0x2225 | 0x2016 => ("‖", false)
    | 0x22C5 => ("⋅", false)
    | 0x2A7D => ("≤", false)
    | 0x2A7E => ("≥", false)
    | 0x2C6 => ("^", false)
    | 0x2DC => ("~", false)
    | 0x2D9 => (".", false)
    | 0x20D7 | 0x27F6 => ("→", false)
    | 0x27F9 => ("⇒", false)
    | 0x27F8 => ("⇐", false)
    | 0x27FA => ("⇔", false)
    | 0x27FC => ("↦", false)
    | other => (ofCode(other), false)
    }
  }
}

/** The name of a sign of MathJax: a letter of a formula is named by its
 * plain letter. */
let nameOf = code =>
  (code >= 0x1D400 && code <= 0x1D7FF) || code == 0x210E
    ? ofCode(code)->String.normalizeByForm(#NFKC)
    : ofCode(code)

/** The signs that take the box MathJax gives them: the fences, the large
 * operators, the root, and the accents over a sign. */
let fitted = [
  0x28,
  0x29,
  0x5B,
  0x5D,
  0x7B,
  0x7D,
  0x7C,
  0x2F,
  0x2223,
  0x2225,
  0x2016,
  0x27E8,
  0x27E9,
  0x221A,
  0x222B,
  0x222E,
  0x2211,
  0x220F,
  0x22C3,
  0x22C2,
  0x5E,
  0x7E,
  0x2C6,
  0x2DC,
  0x2D9,
  0x20D7,
]
/** The signs that are one straight line when they stretch, or over a sign. */
let dashes = [0x2013, 0x2014, 0x2212, 0xAF, 0x5F, 0x2015, 0x2500]

/** A piece of a formula: a sign that draws itself through the formula's
 * transform, from MathJax's units to the sheet's. */
type piece = {
  name: string,
  slanted: bool,
  bar: bool,
  draws: Outline.matrix => option<drawing>,
}

/** A straight stroke through the middle of a box. */
let straight = (box: Outline.box, root) => {
  let middle = (box.bottom +. box.top) /. 2.
  Some(
    Lines([[Outline.placed(root, (box.left, middle)), Outline.placed(root, (box.right, middle))]]),
  )
}

/** A filled rectangle. */
let rectangle = (box: Outline.box, root) => Some(
  Area([
    Outline.placed(root, (box.left, box.top)),
    Outline.placed(root, (box.right, box.top)),
    Outline.placed(root, (box.right, box.bottom)),
    Outline.placed(root, (box.left, box.bottom)),
  ]),
)

/** A sign of MathJax drawn from a line font, in MathJax's box for it, or
 * the reason it cannot be. */
let lineSignOf = (font: Font.t, one: mathSign): result<piece, string> => {
  let stretched = one.clip != None
  let box = one.clip->Option.getOr(one.box)
  if dashes->Array.includes(one.code) && (stretched || one.code == 0xAF) {
    Ok({name: "—", slanted: false, bar: true, draws: straight(box, ...)})
  } else {
    let (sign, slanted) = lineSign(one.code)
    switch font.signs->Dict.get(sign)->Option.flatMap(glyph => glyph.l) {
    | None => Error(noDrawing(ofCode(one.code)))
    | Some(drawing) => {
        let lines =
          drawing->Array.map(line =>
            Array.fromInitializer(~length=line->Array.length / 2, k => (
              line->Array.getUnsafe(2 * k),
              line->Array.getUnsafe(2 * k + 1),
            ))
          )
        // The font's box has y up: its `top` field holds its lowest y.
        let own = Outline.boxOf(lines->Array.flat)
        let (low, high) = (own.top, own.bottom)
        let natural = one.m->Array.getUnsafe(0) *. capital /. font.capital
        let y = one.m->Array.getUnsafe(5)
        let wide = own.right -. own.left
        let tall = high -. low
        let small = 0.01 *. font.capital
        let fits = stretched || fitted->Array.includes(one.code)
        let middle = (box.left +. box.right) /. 2.
        let ownMiddle = (own.left +. own.right) /. 2.
        let placed = if fits && tall > small {
          let sy = (box.top -. box.bottom) /. tall
          // A sign with no width, or one that MathJax stretches, keeps its own width.
          let sx = wide > small && !stretched ? (box.right -. box.left) /. wide : natural
          lines->Array.map(points =>
            points->Array.map(((gx, gy)) => (
              middle +. (gx -. ownMiddle) *. sx,
              box.bottom +. (gy -. low) *. sy,
            ))
          )
        } else {
          let axis = 0.35 *. font.capital
          lines->Array.map(points =>
            points->Array.map(((gx, gy)) => (
              middle +. (gx -. ownMiddle +. (slanted ? lean *. (gy -. axis) : 0.)) *. natural,
              y +. gy *. natural,
            ))
          )
        }
        Ok({
          name: sign,
          slanted,
          bar: false,
          draws: root =>
            Some(Lines(placed->Array.map(points => points->Array.map(Outline.placed(root, _))))),
        })
      }
    }
  }
}

/** A sign of MathJax drawn from its own path, cut to its box when it
 * stretches. */
let fillSignOf = (one: mathSign): piece => {
  name: nameOf(one.code),
  slanted: false,
  bar: false,
  draws: root => {
    let contours = Outline.contours(one.d, ~matrix=Outline.times(root, one.m), ~tolerance)
    let contours = switch one.clip {
    | Some(clip) => {
        let box = Outline.boxOf([
          Outline.placed(root, (clip.left, clip.top)),
          Outline.placed(root, (clip.right, clip.bottom)),
        ])
        contours->Array.map(contour => Outline.clips(contour, box))
      }
    | None => contours
    }
    switch Outline.joins(contours) {
    | [] => None
    | outline => Some(Area(outline))
    }
  },
}

let formula = (font: Font.t, tex, ~display, ~size): result<item, string> => {
  let math = layout(tex, display)
  switch math.error {
  | Some(reason) => Error(`The formula "${tex}" is refused: ${reason}`)
  | None => {
      let signs = switch font.kind {
      | Line =>
        math.signs
        ->Array.filter(one => one.extra != Some(true))
        ->Array.map(lineSignOf(font, _))
      | Fill => math.signs->Array.map(one => Ok(fillSignOf(one)))
      }
      let texts = math.texts->Array.flatMap(text => chars(text.text))
      switch (signs->Array.find(Result.isError), missing(font, texts)) {
      | (Some(Error(reason)), _) => Error(reason)
      | (_, Some(sign)) => Error(noDrawing(sign))
      | _ => {
          let pieces = signs->Array.filterMap(Result.mapOr(_, None, piece => Some(piece)))
          let bars = math.bars->Array.map(box => {
            name: "—",
            slanted: false,
            bar: true,
            draws: switch font.kind {
            | Line => straight(box, ...)
            | Fill => rectangle(box, ...)
            },
          })
          let unit = size /. capital
          Ok({
            width: math.width *. unit,
            up: Math.max(math.height *. unit, ascent *. size),
            down: Math.max(math.depth *. unit, descent *. size),
            draws: (~x, ~base, ~line) => {
              let root = [unit, 0., 0., -.unit, x, base]
              let drawn = [...pieces, ...bars]->Array.filterMap(piece =>
                piece.draws(root)->Option.map(drawing => {
                  sign: piece.name,
                  source: MathJax,
                  slanted: piece.slanted,
                  bar: piece.bar,
                  line,
                  drawing,
                })
              )
              // A text that MathJax has no path for is the font's, at the
              // formula's size: MathJax tells its glyphs with y down.
              let written = math.texts->Array.flatMap(text =>
                run(
                  font,
                  chars(text.text)->Array.map(plain(font, _)),
                  ~matrix=Outline.times(Outline.times(root, text.m), [1., 0., 0., -1., 0., 0.]),
                  ~scale=capital /. font.capital,
                  ~line,
                )
              )
              [...drawn, ...written]
            },
          })
        }
      }
    }
  }
}

// The parts of a text.

type part =
  | Word(string)
  | Inline(string)
  | Display(string)
  /** A blank line of the text: the next line starts lower. */
  | Break

/** A part, and whether a space is before it: "$t$." has none before its dot. */
type spaced = {part: part, gap: bool}

let parts = (text: string): array<spaced> => {
  let found = []
  let gap = ref(false)
  let keeps = part => {
    found->Array.push({part, gap: gap.contents})
    gap := false
  }
  let plain = text =>
    text
    ->String.replaceRegExp(/\*\*|__|`/g, "")
    ->String.splitByRegExp(/(\n[ \t]*\n|\s+)/)
    ->Array.forEach(part =>
      switch part {
      | None | Some("") => ()
      | Some(part) if part->String.trim == "" =>
        if part->String.match(/\n[ \t]*\n/)->Option.isSome {
          keeps(Break)
        }
        gap := true
      | Some(part) => keeps(Word(part))
      }
    )
  // The formulas cut the text: `$$…$$` first, then `$…$`.
  text
  ->String.splitByRegExp(/(\$\$[\s\S]+?\$\$|\$[^$\n]+?\$)/)
  ->Array.forEach(part =>
    switch part {
    | None | Some("") => ()
    | Some(part) if part->String.startsWith("$$") && part->String.length > 4 =>
      keeps(Display(part->String.slice(~start=2, ~end=-2)->String.trim))
    | Some(part)
      if part->String.startsWith("$") && part->String.endsWith("$") && part->String.length > 2 =>
      keeps(Inline(part->String.slice(~start=1, ~end=-1)))
    | Some(part) => plain(part)
    }
  )
  found
}

/** Items that hold together: no space is between them, so no line cuts
 * them apart. */
type group = {items: array<item>, width: float, up: float, down: float}

type row =
  | Flow(array<group>)
  | Centre(item)
  | Skip

let groupOf = (items: array<item>) => {
  items,
  width: items->Array.reduce(0., (sum, item) => sum +. item.width),
  up: items->Array.reduce(0., (most, item) => Math.max(most, item.up)),
  down: items->Array.reduce(0., (most, item) => Math.max(most, item.down)),
}

/** The text at its places in a font: its signs, the base of each of its
 * lines, and its height. `x` and `y` are the left and the top of the text.
 * Refused with the reason when a formula cannot be read or a sign has no
 * drawing. */
let places = (
  text: string,
  ~font: Font.t,
  ~size: float,
  ~width: float,
  ~x=0.,
  ~y=0.,
): result<written, string> => {
  let space =
    font.signs->Dict.get(" ")->Option.mapOr(0.5 *. font.capital, glyph => glyph.w) *.
    size /.
    font.capital
  let refused = ref(None)
  let made = (result: result<item, string>) =>
    switch result {
    | Ok(item) => Some(item)
    | Error(reason) => {
        if refused.contents == None {
          refused := Some(reason)
        }
        None
      }
    }
  // The rows of the text: a run of groups that flows in lines, a formula
  // alone at the centre, or a blank line.
  let rows: array<row> = []
  let flow: ref<array<group>> = ref([])
  let open_: ref<array<item>> = ref([])
  let closesGroup = () =>
    if open_.contents->Array.length > 0 {
      flow := [...flow.contents, groupOf(open_.contents)]
      open_ := []
    }
  let closesFlow = () => {
    closesGroup()
    if flow.contents->Array.length > 0 {
      rows->Array.push(Flow(flow.contents))
      flow := []
    }
  }
  let joins = (item, ~gap) => {
    if gap {
      closesGroup()
    }
    open_ := [...open_.contents, item]
  }
  parts(text)->Array.forEach(({part, gap}) =>
    switch part {
    | Word(text) => made(word(font, text, ~size))->Option.forEach(joins(_, ~gap))
    | Inline(tex) =>
      made(formula(font, tex, ~display=false, ~size))->Option.forEach(joins(_, ~gap))
    | Display(tex) =>
      made(formula(font, tex, ~display=true, ~size))->Option.forEach(item => {
        closesFlow()
        rows->Array.push(Centre(item))
      })
    | Break => {
        closesFlow()
        rows->Array.push(Skip)
      }
    }
  )
  closesFlow()
  switch refused.contents {
  | Some(reason) => Error(reason)
  | None => {
      let signs = []
      let bases = []
      let top = ref(y)
      let lays = (groups: array<group>, ~left) => {
        let up = groups->Array.reduce(ascent *. size, (most, group) => Math.max(most, group.up))
        let down =
          groups->Array.reduce(descent *. size, (most, group) => Math.max(most, group.down))
        let base = top.contents +. up
        let line = bases->Array.length
        let at = ref(left)
        groups->Array.forEach(group => {
          group.items->Array.forEach(item => {
            signs->Array.pushMany(item.draws(~x=at.contents, ~base, ~line))
            at := at.contents +. item.width
          })
          at := at.contents +. space
        })
        bases->Array.push(base)
        top := base +. down +. between *. size
      }
      rows->Array.forEach(row =>
        switch row {
        | Skip => top := top.contents +. between *. size
        | Centre(item) =>
          lays([groupOf([item])], ~left=x +. Math.max(0., (width -. item.width) /. 2.))
        | Flow(groups) => {
            let line: ref<array<group>> = ref([])
            let used = ref(0.)
            groups->Array.forEach(group => {
              let more = (line.contents->Array.length > 0 ? space : 0.) +. group.width
              if line.contents->Array.length > 0 && used.contents +. more > width {
                lays(line.contents, ~left=x)
                line := [group]
                used := group.width
              } else {
                line := [...line.contents, group]
                used := used.contents +. more
              }
            })
            if line.contents->Array.length > 0 {
              lays(line.contents, ~left=x)
            }
          }
        }
      )
      Ok({
        signs,
        bases,
        height: bases->Array.length == 0 ? 0. : top.contents -. between *. size -. y,
      })
    }
  }
}

// The strokes.

let pointOf = ((x, y): Outline.point): Ink.point => {x, y, p: 0.5, t: 0.}

/** Points as the pen keeps a line, at the time 0: curves through them.
 * The raw points are points along the curves, as the pen reads them from a
 * file, for selection and the eraser. */
let line = (points: array<Outline.point>, ~order, ~width=?): Pad.stroke => {
  let line = Smooth.line(points)
  {id: `w${order->Int.toString}`, order, raw: Ink.along(line), ?width, line}
}

/** An outline as the pen keeps a paint area: its points at the time 0. */
let paint = (outline: array<Outline.point>, ~order): Pad.stroke => {
  let raw = outline->Array.map(pointOf)
  {id: `w${order->Int.toString}`, order, raw, line: Straight(raw), area: []}
}

/** The strokes of a written text: a smooth stroke for each line of a line
 * font, and a paint area for each sign of a fill font. Their orders start
 * at `from`; `width` is the width of the lines. */
let strokes = (written: written, ~from=1, ~width=?): array<Pad.stroke> => {
  let order = ref(from - 1)
  let next = () => {
    order := order.contents + 1
    order.contents
  }
  written.signs->Array.flatMap(sign =>
    switch sign.drawing {
    | Lines(lines) => lines->Array.map(points => line(points, ~order=next(), ~width?))
    | Area(outline) => [paint(outline, ~order=next())]
    }
  )
}

/** A text written as strokes, with its height, or the reason of its refusal. */
let writes = (text, ~font, ~size, ~width, ~x=0., ~y=0., ~from=1, ~stroke=?) =>
  places(text, ~font, ~size, ~width, ~x, ~y)->Result.map(written => (
    strokes(written, ~from, ~width=?stroke),
    written.height,
  ))
