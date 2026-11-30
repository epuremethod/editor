// The playground's pad: a pad whose settings and drawing the playground keeps
// in the browser's storage, its view, and the tools to look at it: the event
// log, the recorder and the size of the saved file.

open TiliaReact

let key = "scribble.pen-settings"

let drawingKey = "scribble.drawing"
let themeKey = "scribble.theme"

/** The theme the Theme switch last chose: maia's light and dark themes. */
let (theme, setsTheme) = Tilia.signal(Browser.stored(themeKey)->Option.getOr("light"))

let pad = Pad.make(
  ~settings=?Browser.stored(key)->Option.flatMap(text =>
    try Some(JSON.parseOrThrow(text)) catch {
    | _ => None
    }
  ),
  ~onSettings=json => Browser.stores(key, JSON.stringify(json)),
  ~onTheme=next => {
    Browser.stores(themeKey, next)
    setsTheme(next)
  },
)

// `?effect=check` or `?effect=write` tries a shader effect.
switch %raw(`new URLSearchParams(location.search).get("effect")`) {
| Nullable.Value("check") => pad.effect = Effects.check(~start=%raw(`performance.now() / 1000`))
| Nullable.Value("write") => pad.effect = Effects.write
| _ => ()
}

// `?backdrop` lays a printed page under the ink, and the ink glazes it.
let printed: bool = %raw(`new URLSearchParams(location.search).has("backdrop")`)
if printed {
  pad.lays(Some(Printed.backdrop()))
}

let (saved, says) = Tilia.signal("")

/** The ink as drawn, while the meter shows it several times. */
let original: ref<option<array<Pad.stroke>>> = ref(None)

/** Keeps the drawing in the browser's storage, as the file: never while
 * the meter shows the ink several times. */
let saves = async () => if original.contents == None {
  let bytes = await File.encode(pad.strokes, pad.settings)
  Browser.stores(drawingKey, File.toBase64(bytes))
  let kib = Int.toFloat(bytes->File.byteCount) /. 1024.
  says(`${pad.strokes->Array.length->Int.toString} strokes · ${kib->Float.toFixed(~digits=1)} KiB`)
}

switch Browser.stored(drawingKey) {
| Some(text) if text != "" =>
  try pad.loads(File.decode(File.ofBase64(text))) catch {
  | _ => ()
  }
| _ => ()
}

/** A drawing saves itself 2 s after the last change of its strokes, and never
 * while a pen or a finger is down. */
let () = {
  let timer = ref(None)
  let changed = ref(false)
  let known = ref(pad.strokes)
  let cancel: unit => unit = Tilia.watch(() => (pad.strokes, pad.gesture), ((strokes, gesture)) => {
    if strokes !== known.contents {
      known := strokes
      changed := true
    }
    timer.contents->Option.forEach(clearTimeout)
    timer := None
    switch gesture {
    | Idle if changed.contents =>
      timer := Some(setTimeout(() => {
        timer := None
        changed := false
        saves()->ignore
      }, 2000))
    | _ => ()
    }
  })
  ignore(cancel)
}

/** `?debug` in the address shows the diagnostic line and the events log. */
let debug: bool = %raw(`new URLSearchParams(location.search).has("debug")`)

/** The pointers that are down now, as "pen#3", and a note on the last pen
 * contact that had no up. */
let (downs, setsDowns) = Tilia.signal(([]: array<string>))
let (note, setsNote) = Tilia.signal("")

let hears = (name, event: Browser.pointerEvent) => {
  Log.keeps(name, event)
  if debug {
    let label = `${event.pointerType}#${event.pointerId->Int.toString}`
    switch name {
    | "down" => {
        setsNote(
          event.pointerType != "touch" &&
            switch pad.gesture {
            | Writing(_) => true
            | _ => false
            }
            ? "the contact before had no up"
            : "",
        )
        setsDowns([...downs.value->Array.filter(one => one != label), label])
      }
    | "up" | "cancel" => setsDowns(downs.value->Array.filter(one => one != label))
    | "control" if event.pointerType != "touch" => pad.outcome = "refused: on a control"
    | _ => ()
    }
  }
}

let number = Ink.number

/** The last events the browser sent: a time, a name, the pointer. */
module Events = {
  @react.component
  let make = leaf(() =>
    Log.shown.value
      ? <pre className="log">
          {Log.lines.value
          ->Array.map(line =>
            `${(line.at /. 1000.)->Float.toFixed(~digits=3)} ${line.name}${line.count > 1
                ? ` ×${line.count->Int.toString}`
                : ""} ${line.kind} #${line.id->Int.toString} ${number(line.x)},${number(line.y)} p${line.pressure->Float.toFixed(~digits=2)}`
          )
          ->Array.join("\n")
          ->React.string}
        </pre>
      : React.null
  )
}

let showsPicture: string => unit = %raw(`png => {
  const page = window.open()
  if (page) page.document.body.innerHTML = '<img style="max-width:100%" src="data:image/png;base64,' + png + '">'
}`)

/** A picture of the part of the pad in view, at 2 pixels for each unit. */
let snapshots = () => {
  let view = pad.view
  pad.snapshot(
    ~x=view.x,
    ~y=view.y,
    ~width=pad.pane.width /. view.zoom,
    ~height=pad.pane.height /. view.zoom,
    ~scale=2.,
  )
}

/** How many times the meter shows the ink. */
let (factor, setsFactor) = Tilia.signal(1)

/** A stroke moved down, as a copy of its own. */
let movedDown = (stroke: Pad.stroke, ~dy, ~copy) => {
  let shift = {...Ink.noShift, offset: {x: 0., y: dy}}
  let down = (point: Ink.point) => Ink.shifted(point, shift)
  {
    ...stroke,
    id: `${stroke.id}-copy${copy->Int.toString}`,
    raw: stroke.raw->Array.map(down),
    line: ?stroke.line->Option.map(line => Ink.shiftedLine(line, shift)),
    area: ?stroke.area->Option.map(cuts => cuts->Array.map(cut => {...cut, a: down(cut.a), b: down(cut.b)})),
  }
}

/** Shows the ink `times` times, each copy under the one before, as lea's
 * ×2 does. The ink as drawn comes back at 1. */
let scales = times => {
  let own = original.contents->Option.getOr(pad.strokes)
  if times <= 1 {
    original := None
    pad.loads(own)
    setsFactor(1)
  } else {
    original := Some(own)
    let points = own->Array.flatMap(stroke => stroke.raw)
    let box = Ink.bounds(points)
    let step = points == [] ? 0. : box.bottom -. box.top +. 50.
    pad.loads(
      Array.fromInitializer(~length=times, copy =>
        copy == 0 ? own : own->Array.map(stroke => movedDown(stroke, ~dy=step *. Int.toFloat(copy), ~copy))
      )->Array.flat,
    )
    setsFactor(times)
  }
}

/** Lines of the topology course, written by the pen in the Hershey font. */
let course = [
  "Definition. A subset $U$ of a metric space $X$ is open when every point of $U$ is the center of a ball that lies inside $U$.",
  "Theorem. A union of open sets is open, and a finite intersection of open sets is open.",
  "Proof. Let $x$ lie in the union. Then $x$ lies in one of the sets, and a ball around $x$ lies inside it.",
  "Definition. A set is closed when its complement is open. The closure of a set is the smallest closed set that holds it.",
  "Definition. A map $f : X \\to Y$ is continuous when $f^{-1}(V)$ is open for every open set $V$ of $Y$.",
  "Theorem. A closed subset of a compact space is compact, and the image of a compact space by a continuous map is compact.",
]->Array.join("\n\n")

/** Writes the course under the ink, as the ink as drawn. */
let writesCourse = () => {
  scales(1)
  let box = Ink.bounds(pad.strokes->Array.flatMap(stroke => stroke.raw))
  let y = pad.strokes == [] ? 40. : box.bottom +. 60.
  let from = pad.strokes->Array.reduce(0, (most, stroke) => Math.Int.max(most, stroke.order->Option.getOr(0))) + 1
  switch Written.writes(course, ~font=Hershey.font, ~size=12., ~width=760., ~x=40., ~y, ~from) {
  | Ok((strokes, _)) => pad.loads([...pad.strokes, ...strokes])
  | Error(reason) => says(reason)
  }
}

/** What the painter measures of itself, read by the meter. */
let meter = Painter.meterOf()

/** The meter's choice of painter: the new one, or the one of 9f0c557, with
 * its mesh of triangles and no culling, to compare. */
let (old, setsOld) = Tilia.signal(false)

let oldPaints: ScribbleView.painting = (pad, ~host, ~canvas) =>
  OldPainter.make(pad, ~host, ~canvas, ~meter)->Option.map(painter => () => OldPainter.dispose(painter))

let animates: (float => unit) => unit = %raw(`callback => requestAnimationFrame(callback)`)

/** The ink's factor and its buttons. */
module MeterButtons = {
  @react.component
  let make = leaf(() =>
    <div className="meter__buttons">
      <button className="word" onClick={_ => scales(factor.value / 2)}> {React.string("/2")} </button>
      <span> {React.string(`×${factor.value->Int.toString}`)} </span>
      <button className="word" onClick={_ => scales(factor.value * 2)}> {React.string("×2")} </button>
      <button className="word" onClick={_ => writesCourse()}> {React.string("course")} </button>
      <button className={old.value ? "word" : "word on"} onClick={_ => setsOld(false)}>
        {React.string("new")}
      </button>
      <button className={old.value ? "word on" : "word"} onClick={_ => setsOld(true)}>
        {React.string("old")}
      </button>
    </div>
  )
}

/** Raised at each change the page serves, so a reload shows that it took. */
let version = "v2"

/** The frame rate of the page and the painter's own time, over the last
 * second, with the buttons that show the ink several times. */
module Meter = {
  @react.component
  let make = () => {
    let (shown, setsShown) = React.useState(() => [])
    React.useEffect0(() => {
      let frames = []
      let running = ref(true)
      let rec loop = now => {
        frames->Array.push(now)
        while frames->Array.get(0)->Option.mapOr(false, at => at < now -. 1000.) {
          frames->Array.shift->ignore
        }
        if running.contents {
          animates(loop)
        }
      }
      animates(loop)
      let ms = value => value->Float.toFixed(~digits=1)
      let timer = setInterval(() => {
        let worst = ref(0.)
        frames->Array.forEachWithIndex((at, index) =>
          if index > 0 {
            worst := Math.max(worst.contents, at -. frames->Array.getUnsafe(index - 1))
          }
        )
        let draws = meter.draws->Array.map(((_, took)) => took)
        let sum = draws->Array.reduce(0., (sum, took) => sum +. took)
        let average = draws == [] ? 0. : sum /. Int.toFloat(draws->Array.length)
        let most = draws->Array.reduce(0., Math.max)
        setsShown(_ => [
          `${frames->Array.length->Int.toString} fps · worst ${ms(worst.contents)} ms`,
          `draws ${draws->Array.length->Int.toString}/s · js ${ms(average)} ms · worst ${ms(most)} ms`,
          old.value
            ? `indices ${meter.curves->Int.toString} of ${meter.total->Int.toString}`
            : `curves ${meter.curves->Int.toString} of ${meter.total->Int.toString}`,
          `strokes ${pad.strokes->Array.length->Int.toString}`,
        ])
      }, 250)
      Some(() => {
        running := false
        clearInterval(timer)
      })
    })
    <div className="meter">
      <div> {React.string(version)} </div>
      {shown->Array.map(line => <div key=line> {React.string(line)} </div>)->React.array}
      <MeterButtons />
    </div>
  }
}

/** The size of the saved file, a blank page and a picture of the view. */
module Drawing = {
  @react.component
  let make = leaf(() =>
    <div className="setting drawing">
      <span> {React.string(saved.value)} </span>
      <button className="word" onClick={_ => {
        original := None
        setsFactor(1)
        pad.clears()
        saves()->ignore
      }}> {React.string("blank")} </button>
      <button className="word" onClick={_ =>
        snapshots()->Promise.thenResolve(picture => picture->Option.forEach(showsPicture))->ignore
      }> {React.string("snapshot")} </button>
    </div>
  )
}

/** Shows, hides or clears the event log, at the bottom left. */
module Shown = {
  @react.component
  let make = leaf(() => {
    let choice = (current, value, label) =>
      <button className={current ? "word on" : "word"} onClick={_ => Log.shows(value)}>
        {React.string(label)}
      </button>
    <div className="setting events-toggle">
      <span> {React.string("events")} </span>
      <span className="words">
        {choice(Log.shown.value, true, "show")}
        {choice(!Log.shown.value, false, "hide")}
        <button className="word" onClick={_ => Log.clears()}> {React.string("clear")} </button>
      </span>
    </div>
  })
}

@val @scope("document")
external surface: string => Nullable.t<Dom.element> = "querySelector"

/** The recorder's sign, at the top left: + starts, ■ stops and keeps. */
module Record = {
  @react.component
  let make = leaf(() => {
    let recording = Recorder.current.value->Option.isSome
    <div className="recorder">
      <button
        className={recording ? "sign sign--record on" : "sign sign--record"}
        onClick={_ =>
          if recording {
            Recorder.stops()->ignore
          } else {
            let screen =
              surface(".scribble__surface")
              ->Nullable.toOption
              ->Option.mapOr(({width: 0., height: 0.}: Case.screen), element => {
                let box = element->Browser.rect
                {width: box.width, height: box.height}
              })
            Recorder.starts(pad, ~screen)
          }}>
        <Icon svg={recording ? Icon.stop : Icon.record} />
      </button>
      <span className="recorder__said"> {React.string(recording ? "" : Recorder.said.value)} </span>
    </div>
  })
}

/** The state of the pad, in one line at the corner. */
module Debug = {
  let phase = (gesture: Gesture.state) =>
    switch gesture {
    | Idle => "idle"
    | Writing({pen}) => `writing #${pen->Int.toString}`
    | Pressing({finger, moved}) => `finger #${finger->Int.toString}${moved ? " dragging" : ""}`
    | Pinching(_) => "pinch"
    | Lingering({finger}) => `lingering #${finger->Int.toString}`
    }

  @react.component
  let make = leaf(() =>
    <div className="debug">
      {React.string(
        `${phase(pad.gesture)} | down: ${downs.value->Array.join(" ")} | live: ${pad.live != None ? "yes" : "no"} | selection: ${pad.selection->Array.length->Int.toString} | strokes: ${pad.strokes->Array.length->Int.toString} | tool: ${pad.settings.tool} | last pen: ${pad.outcome}${note.value == "" ? "" : ` (${note.value})`}`,
      )}
    </div>
  )
}

/** The recorder posts to the dev server, so the website has no use for it. */
let dev: bool = %raw(`import.meta.env.DEV`)

/** The page: the app sets maia's theme on the document, and the pen reads it. */
module Page = {
  @react.component
  let make = leaf(() => {
    let current = theme.value
    React.useEffect1(() => {
      Browser.setTheme(current == "dark" ? "midnight" : "paper")
      None
    }, [current])
    <ScribbleView
      key={old.value ? "old" : "new"}
      painter=?{old.value ? Some(oldPaints) : None}
      pad
      theme=current
      mode={printed ? #glaze : #cover}
      onEvent=hears
      onPoint=Recorder.keeps
      tools={<>
        {dev || debug ? <Events /> : React.null}
        {dev ? <Record /> : React.null}
        <Drawing />
        {dev || debug ? <Shown /> : React.null}
        {debug ? <Debug /> : React.null}
        {dev || debug ? <Meter /> : React.null}
      </>}
      meter
    />
  })
}

if debug {
  Log.shows(true)
}

switch ReactDOM.querySelector("#root") {
| Some(root) => ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(<Page />)
| None => ()
}
