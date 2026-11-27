// The written lab: the signs of a font, and a text written in it by the
// pen. The font switch chooses a line font (Hershey) or a fill font (Latin
// Modern). The glyph table draws every sign of the font; the text
// pane loads the written strokes into a pad, so they show as the pen draws
// them.

let number = Ink.number
let text = React.string

let fonts = [("line", "Hershey", Hershey.font), ("fill", "Latin Modern", LatinModern.font)]

let sample = `Une partie $F$ de $X$ est fermée si $X \\setminus F$ est ouverte.

Une application $f : X \\to Y$ est continue si, pour tout ouvert $U$ de $Y$,
$$f^{-1}(U) \\in \\mathcal{T}_X.$$

Toute partie fermée d'un compact est compacte, et $\\overline{A} = \\bigcap_{F \\supseteq A} F$.`

let formula = `$$\\forall \\varepsilon > 0,\\ \\exists \\delta > 0 : \\left| \\frac{f(x) - f(a)}{\\sqrt{x^2 + 1}} \\right| < \\varepsilon$$`

/** The points that Written makes at this height, shown in the table. */
let shownHeight = 28.

let choice = (current, label, chooses) =>
  <button className={current ? "word on" : "word"} onClick={_ => chooses()}> {text(label)} </button>

let pointsAttribute = (points: array<Outline.point>) =>
  points->Array.map(((x, y)) => `${number(x)},${number(y)}`)->Array.join(" ")

/** A line of a line font: the curves through its points. */
let drawnLine = (line: array<Outline.point>, ~width, ~key) =>
  switch Smooth.line(line) {
  | Bezier(curves) => {
      let at = (p: Ink.point) => `${number(p.x)} ${number(p.y)}`
      let d =
        curves
        ->Array.mapWithIndex((c, k) =>
          `${k == 0 ? `M${at(c.p0)}` : ""}C${at(c.c1)} ${at(c.c2)} ${at(c.p3)}`
        )
        ->Array.join("")
      <path key className="written__line" d strokeWidth=width />
    }
  | _ => <polyline key className="written__line" points={pointsAttribute(line)} strokeWidth=width />
  }

/** Points as small dots, `r` in the units of the drawing. */
let dots = (points: array<Outline.point>, ~r) =>
  points
  ->Array.mapWithIndex(((x, y), k) =>
    <circle key={Int.toString(k)} className="written__point" cx={number(x)} cy={number(y)} r={number(r)} />
  )
  ->React.array

/** A sign of a font: its lines or its filled outline, y up in the font's units. */
module Glyph = {
  @react.component
  let make = (~font: Font.t, ~sign: string, ~glyph: Font.glyph, ~points: bool) => {
    let cap = font.capital
    let margin = font.margin->Option.getOr(0.)
    let left = -0.1 *. cap +. margin
    let width = Math.max(glyph.w, 0.3 *. cap) +. 0.2 *. cap
    let r = 0.018 *. cap
    let drawing = switch font.kind {
    | Line => {
        let lines =
          glyph.l
          ->Option.getOr([])
          ->Array.map(line =>
            Array.fromInitializer(~length=line->Array.length / 2, k => (
              line->Array.getUnsafe(2 * k),
              line->Array.getUnsafe(2 * k + 1),
            ))
          )
        <>
          {lines
          ->Array.mapWithIndex((line, k) =>
            drawnLine(line, ~width=number(0.06 *. cap), ~key=Int.toString(k))
          )
          ->React.array}
          {points ? dots(lines->Array.flat, ~r) : React.null}
        </>
      }
    | Fill => {
        let d = glyph.d->Option.getOr("")
        let tolerance = Written.tolerance *. cap /. shownHeight
        let outline = Outline.joins(
          Outline.contours(d, ~matrix=[1., 0., 0., 1., 0., 0.], ~tolerance),
        )
        <>
          <path className={points ? "written__fill written__fill--faint" : "written__fill"} d />
          {points ? dots(outline, ~r) : React.null}
        </>
      }
    }
    let code =
      sign
      ->String.codePointAt(0)
      ->Option.getOr(0)
      ->Int.toString(~radix=16)
      ->String.toUpperCase
      ->String.padStart(4, "0")
    <figure className="written__glyph">
      <svg viewBox={`${number(left)} ${number(-1.25 *. cap)} ${number(width)} ${number(1.7 *. cap)}`}>
        <line className="written__base" x1={number(left)} x2={number(left +. width)} y1="0" y2="0" />
        <g transform="scale(1,-1)"> drawing </g>
      </svg>
      <figcaption>
        <b> {text(sign == " " ? "space" : sign)} </b>
        <span> {text(`U+${code}`)} </span>
      </figcaption>
    </figure>
  }
}

/** A written sign, y down in pad units, in a box of its own. */
module Placed = {
  @react.component
  let make = (~sign: Written.placed, ~points: bool) => {
    let box = Written.boxOf(sign)
    let margin = 2.
    let r = 0.25
    let view = `${number(box.left -. margin)} ${number(box.top -. margin)} ${number(
        box.right -. box.left +. 2. *. margin,
      )} ${number(box.bottom -. box.top +. 2. *. margin)}`
    <figure className="written__glyph written__glyph--placed">
      <svg viewBox=view>
        {switch sign.drawing {
        | Lines(lines) =>
          <>
            {lines
            ->Array.mapWithIndex((line, k) => drawnLine(line, ~width="0.9", ~key=Int.toString(k)))
            ->React.array}
            {points ? dots(lines->Array.flat, ~r) : React.null}
          </>
        | Area(outline) =>
          <>
            <polygon
              className={points ? "written__fill written__fill--faint" : "written__fill"}
              points={pointsAttribute(outline)}
            />
            {points ? dots(outline, ~r) : React.null}
          </>
        }}
      </svg>
      <figcaption>
        <b> {text(sign.sign)} </b>
        <span> {text(sign.source == Written.Font ? "font" : "MathJax")} </span>
      </figcaption>
    </figure>
  }
}

module Glyphs = {
  @react.component
  let make = (~font: Font.t, ~points: bool) => {
    let signs = font.signs->Dict.toArray->Array.toSorted(((a, _), (b, _)) => String.compare(a, b))
    let math = Written.places(formula, ~font, ~size=shownHeight, ~width=4000.)
    <div className="written__glyphs">
      <h2> {text(`${font.name}: ${signs->Array.length->Int.toString} signs`)} </h2>
      <div className="written__table">
        {signs
        ->Array.map(((sign, glyph)) => <Glyph key=sign font sign glyph points />)
        ->React.array}
      </div>
      <h2> {text("The signs of a formula, as Written draws them")} </h2>
      <p className="written__formula"> {text(formula)} </p>
      {switch math {
      | Ok(written) =>
        <div className="written__table">
          {written.signs
          ->Array.mapWithIndex((sign, k) => <Placed key={Int.toString(k)} sign points />)
          ->React.array}
        </div>
      | Error(reason) => <p className="written__refused"> {text(reason)} </p>
      }}
    </div>
  }
}

let pad = Pad.make()

module Text = {
  @react.component
  let make = TiliaReact.leaf((
    ~font: Font.t,
    ~written: string,
    ~width: float,
    ~size: float,
  ) => {
    let result = Written.writes(written, ~font, ~size, ~width, ~x=40., ~y=40.)
    React.useEffect4(() => {
      switch result {
      | Ok((strokes, _)) => pad.loads(strokes)
      | Error(_) => pad.loads([])
      }
      None
    }, (font, written, width, size))
    <div className="written__pad">
      <ScribbleView pad />
      <div
        className="written__width"
        style={{left: `${number((40. -. pad.view.x) *. pad.view.zoom)}px`, width: `${number(width *. pad.view.zoom)}px`}}
      />
      {switch result {
      | Ok(_) => React.null
      | Error(reason) => <p className="written__refused written__refused--over"> {text(reason)} </p>
      }}
    </div>
  })
}

module Page = {
  @react.component
  let make = () => {
    let (kind, setKind) = React.useState(() => "line")
    let (tab, setTab) = React.useState(() => "text")
    let (points, setPoints) = React.useState(() => false)
    let (written, setWritten) = React.useState(() => sample)
    let (width, setWidth) = React.useState(() => 560.)
    let (size, setSize) = React.useState(() => 18.)
    let font =
      fonts
      ->Array.find(((one, _, _)) => one == kind)
      ->Option.mapOr(Hershey.font, ((_, _, font)) => font)
    <div className="lab">
      <aside className="lab__side">
        <h1> {text("written lab")} </h1>
        <div className="setting">
          <span> {text("font")} </span>
          <span className="words">
            {fonts
            ->Array.map(((one, name, _)) =>
              <React.Fragment key=one>
                {choice(kind == one, `${one}: ${name}`, () => setKind(_ => one))}
              </React.Fragment>
            )
            ->React.array}
          </span>
        </div>
        <div className="setting">
          <span> {text("show")} </span>
          <span className="words">
            {choice(tab == "text", "text", () => setTab(_ => "text"))}
            {choice(tab == "glyphs", "glyphs", () => setTab(_ => "glyphs"))}
          </span>
        </div>
        {tab == "glyphs"
          ? <div className="setting">
              <span> {text("points")} </span>
              <span className="words">
                {choice(points, "on", () => setPoints(_ => true))}
                {choice(!points, "off", () => setPoints(_ => false))}
              </span>
            </div>
          : <>
              <ScribbleView.Slider
                label="width" value=width min=120. max=1200. step=10. sets={value => setWidth(_ => value)}
              />
              <ScribbleView.Slider
                label="height" value=size min=8. max=48. step=1. sets={value => setSize(_ => value)}
              />
              <h2> {text("text")} </h2>
              <textarea
                className="written__text"
                value=written
                onChange={event => {
                  let value = (event->ReactEvent.Form.target)["value"]
                  setWritten(_ => value)
                }}
              />
            </>}
      </aside>
      <main className="written__main">
        {tab == "glyphs" ? <Glyphs font points /> : <Text font written width size />}
      </main>
    </div>
  }
}

switch ReactDOM.querySelector("#root") {
| Some(root) => ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(<Page />)
| None => ()
}
