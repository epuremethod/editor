// The ink lab: the recorded cases, replayed into a pad, drawn by the ways
// to draw the ink. Play replays a case at its real speed, so the line is
// seen while it is written; end shows the result at once. Two panes, one
// way in each, compare them on the same case.

let number = Ink.number
let text = React.string

/** The cases: from the dev server, which reads packages/pen/cases; or, in the
 * docs, from the cases.json built beside the page. */
let load: unit => promise<array<Case.t>> = %raw(`async () => {
  try {
    const live = await fetch("/__cases")
    if (live.ok && (live.headers.get("content-type") ?? "").includes("json")) return await live.json()
  } catch {}
  const built = await fetch("cases.json")
  return built.ok ? await built.json() : []
}`)

let frame: (float => unit) => unit = %raw(`callback => requestAnimationFrame(callback)`)

let storage: Pad.storage = {read: _ => None, write: (_, _) => ()}

/** The strokes and the live stroke of a case at a time. */
let replay = (case: Case.t, ~until: float) => {
  let pad = Pad.make(~storage)
  Case.replays(pad, case, ~until)
  (pad.strokes->Array.map(stroke => stroke.raw), pad.live->Option.map(live => live.raw->Array.copy))
}

/** The box of all the case's strokes, so the frame stays still during play. */
let frameOf = (case: Case.t) => {
  let (strokes, _) = replay(case, ~until=Case.duration(case))
  switch strokes->Array.flat {
  | [] => {Ink.left: 0., top: 0., right: 100., bottom: 100.}
  | points => Ink.bounds(points)
  }
}

let choice = (current, label, chooses) =>
  <button className={current ? "word on" : "word"} onClick={_ => chooses()}> {text(label)} </button>

/** The sliders of one way to draw, and the choice of the way. */
module Way = {
  @react.component
  let make = (~settings: Ink.settings, ~sets: Ink.settings => unit) => {
    let slider = (label, value, min, max, step, change) =>
      <ScribbleView.Slider label value min max step sets=change />
    <div className="way">
      <div className="setting">
        <span> {text("ink")} </span>
        <span className="words">
          {Ink.modes
          ->Array.map(mode =>
            <React.Fragment key=mode>
              {choice(settings.mode == mode, mode, () => sets({...settings, mode}))}
            </React.Fragment>
          )
          ->React.array}
        </span>
      </div>
      {switch settings.mode {
      | "window" =>
        <>
          {slider("tolerance", settings.tolerance, 0.05, 4., 0.05, tolerance => sets({...settings, tolerance}))}
          {slider("window", settings.window, 4., 80., 2., window => sets({...settings, window}))}
        </>
      | "lift" => slider("tolerance", settings.tolerance, 0.05, 4., 0.05, tolerance => sets({...settings, tolerance}))
      | "filter" =>
        <>
          {slider("cutoff", settings.cutoff, 0.1, 10., 0.1, cutoff => sets({...settings, cutoff}))}
          {slider("beta", settings.beta, 0., 0.2, 0.002, beta => sets({...settings, beta}))}
        </>
      | _ => React.null
      }}
    </div>
  }
}

/** One case drawn one way, at a time. */
module Pane = {
  @react.component
  let make = (
    ~case: Case.t,
    ~box: Ink.bounds,
    ~until: float,
    ~settings: Ink.settings,
    ~width: float,
    ~zoom: float,
    ~points: bool,
  ) => {
    let (strokes, live) = React.useMemo2(() => replay(case, ~until), (case, until))
    let margin = 10.
    let w = box.right -. box.left +. 2. *. margin
    let h = box.bottom -. box.top +. 2. *. margin
    let path = (raw, ~lifted) =>
      <path className="ink ink--line" d={Ink.drawn(raw, settings, ~lifted)} strokeWidth={number(width)} />
    let dot = (key, point: Ink.point, className) =>
      <circle key className cx={number(point.x)} cy={number(point.y)} r="0.4" />
    // The points the way keeps: the raw or filtered points; or the curves'
    // anchors, their control points with their arms, and the tail.
    let dots = (raw, ~lifted) =>
      points
        ? switch Ink.kept(raw, settings, ~lifted) {
          | Points(kept) => kept->Array.mapWithIndex((point, index) => dot(index->Int.toString, point, "lab__point"))->React.array
          | Fitted(curves, tail) =>
            <>
              {curves
              ->Array.mapWithIndex((c, index) => {
                let key = index->Int.toString
                <g key>
                  <path
                    className="lab__arm"
                    d={`M${Ink.at(c.p0)}L${Ink.at(c.c1)}M${Ink.at(c.p3)}L${Ink.at(c.c2)}`}
                  />
                  {dot("c1", c.c1, "lab__control")}
                  {dot("c2", c.c2, "lab__control")}
                  {dot("p0", c.p0, "lab__anchor")}
                  {dot("p3", c.p3, "lab__anchor")}
                </g>
              })
              ->React.array}
              {tail->Array.mapWithIndex((point, index) => dot(`t${index->Int.toString}`, point, "lab__point"))->React.array}
            </>
          }
        : React.null
    // How much the way keeps, for the whole case at this time: numbers.
    let count = {
      let all = live->Option.mapOr(strokes, raw => [...strokes, raw])
      all->Array.reduce((0, 0), ((kept, curves), raw) =>
        switch Ink.kept(raw, settings, ~lifted=true) {
        | Points(points) => (kept + points->Array.length, curves)
        | Fitted(fitted, tail) => (kept + tail->Array.length, curves + fitted->Array.length)
        }
      )
    }
    <div className="lab__pane">
      <svg
        width={number(w *. zoom)}
        height={number(h *. zoom)}
        viewBox={`${number(box.left -. margin)} ${number(box.top -. margin)} ${number(w)} ${number(h)}`}>
        {strokes
        ->Array.mapWithIndex((raw, index) =>
          <g key={index->Int.toString}> {path(raw, ~lifted=true)} {dots(raw, ~lifted=true)} </g>
        )
        ->React.array}
        {switch live {
        | Some(raw) => <g> {path(raw, ~lifted=false)} {dots(raw, ~lifted=false)} </g>
        | None => React.null
        }}
      </svg>
      <p className="lab__count">
        {text({
          let (kept, curves) = count
          switch curves {
          | 0 => `${kept->Int.toString} points · ${(kept * 2)->Int.toString} numbers`
          | _ =>
            `${curves->Int.toString} curves · ${(curves * 6 + strokes->Array.length * 2)->Int.toString} numbers`
          }
        })}
      </p>
    </div>
  }
}

@react.component
let make = () => {
  let (cases, setCases) = React.useState(() => [])
  let (chosen, choose) = React.useState(() => 0)
  let (until, setUntil) = React.useState(() => Float.Constants.positiveInfinity)
  let (playing, setPlaying) = React.useState(() => false)
  let (speed, setSpeed) = React.useState(() => 1.)
  let (zoom, setZoom) = React.useState(() => 1.)
  let (width, setWidth) = React.useState(() => Ink.defaults.width)
  let (points, setPoints) = React.useState(() => false)
  let (compare, setCompare) = React.useState(() => true)
  let (theme, setTheme) = React.useState(() => "paper")
  let (a, setA) = React.useState(() => {...Ink.defaults, mode: "exact"})
  let (b, setB) = React.useState(() => {...Ink.defaults, mode: "window", tolerance: 1., window: 12.})

  React.useEffect0(() => {
    load()->Promise.thenResolve(all => setCases(_ => all))->ignore
    None
  })
  React.useEffect1(() => {
    Browser.setTheme(theme)
    None
  }, [theme])

  let case = cases->Array.get(chosen)
  let duration = case->Option.mapOr(0., Case.duration)
  let box = React.useMemo1(() => case->Option.mapOr({Ink.left: 0., top: 0., right: 100., bottom: 100.}, frameOf), [case])

  // Play: the time goes on with the clock, at the speed, to the end.
  React.useEffect2(() => {
    if playing {
      let started = Browser.now()
      let stopped = ref(false)
      let rec tick = _ =>
        if !stopped.contents {
          let at = (Browser.now() -. started) *. speed
          setUntil(_ => at)
          if at < duration {
            frame(tick)
          } else {
            setPlaying(_ => false)
          }
        }
      frame(tick)
      Some(() => stopped := true)
    } else {
      None
    }
  }, (playing, speed))

  <main className="lab">
    <aside className="lab__side">
      <h1> {text("ink lab")} </h1>
      <nav className="lab__cases">
        {switch cases {
        | [] => <p className="lab__empty"> {text("No case yet: record one on the pad with +.")} </p>
        | _ =>
          cases
          ->Array.mapWithIndex((one, index) =>
            <button
              key=one.name
              className={index == chosen ? "word on" : "word"}
              onClick={_ => {
                choose(_ => index)
                setPlaying(_ => false)
                setUntil(_ => Float.Constants.positiveInfinity)
              }}>
              {text(`${one.name} · ${(Case.duration(one) /. 1000.)->Float.toFixed(~digits=1)} s`)}
            </button>
          )
          ->React.array
        }}
      </nav>
      <div className="setting">
        <span> {text("replay")} </span>
        <span className="words">
          {choice(playing, "play", () => setPlaying(_ => true))}
          {choice(!playing && until >= duration, "end", () => {
            setPlaying(_ => false)
            setUntil(_ => Float.Constants.positiveInfinity)
          })}
        </span>
      </div>
      <div className="setting">
        <span> {text("speed")} </span>
        <span className="words">
          {[0.1, 0.25, 1.]
          ->Array.map(one =>
            <React.Fragment key={one->Float.toString}>
              {choice(speed == one, `${one->Float.toString}×`, () => setSpeed(_ => one))}
            </React.Fragment>
          )
          ->React.array}
        </span>
      </div>
      <ScribbleView.Slider label="zoom" value=zoom min=0.5 max=12. step=0.5 sets={value => setZoom(_ => value)} />
      <ScribbleView.Slider label="width" value=width min=0.3 max=6. step=0.1 sets={value => setWidth(_ => value)} />
      <div className="setting">
        <span> {text("points")} </span>
        <span className="words">
          {choice(points, "show", () => setPoints(_ => true))}
          {choice(!points, "hide", () => setPoints(_ => false))}
        </span>
      </div>
      <div className="setting">
        <span> {text("panes")} </span>
        <span className="words">
          {choice(!compare, "one", () => setCompare(_ => false))}
          {choice(compare, "two", () => setCompare(_ => true))}
        </span>
      </div>
      <div className="setting">
        <span> {text("theme")} </span>
        <span className="words">
          {Ink.themes
          ->Array.map(one => <React.Fragment key=one> {choice(theme == one, one, () => setTheme(_ => one))} </React.Fragment>)
          ->React.array}
        </span>
      </div>
      <h2> {text(compare ? "left" : "the way")} </h2>
      <Way settings=a sets={settings => setA(_ => settings)} />
      {compare
        ? <>
            <h2> {text("right")} </h2>
            <Way settings=b sets={settings => setB(_ => settings)} />
          </>
        : React.null}
    </aside>
    <section className={compare ? "lab__panes lab__panes--two" : "lab__panes"}>
      {switch case {
      | None => React.null
      | Some(case) =>
        <>
          <Pane case box until settings=a width zoom points />
          {compare ? <Pane case box until settings=b width zoom points /> : React.null}
        </>
      }}
    </section>
  </main>
}
