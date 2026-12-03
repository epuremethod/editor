// The image rule. The row it shows is the atom's use `src`, and the host
// gives the image of that row as far as the storage has brought it. An
// image this device uploads draws its file, with the upload over it. An
// image on its way down draws a placeholder of its size, with the download
// in its center. Once stored and on the device, it draws the image alone.
// Its pane is the placement widget: the float, the width, and a new file.

type meta = {
  record: string,
  object: string,
  width: int,
  height: int,
  title: string,
  description: string,
}

type upload =
  | Waiting
  | Offline
  | Sending
  | Saving
  | Retrying(string)
  | Stopped(string)

type download =
  | Offline
  | Receiving
  | Checking

type progress<'state> = {done: float, total: float, state: 'state}

type t =
  | Loading(string)
  | Uploading({record: string, meta: option<meta>, src: string, progress: option<progress<upload>>})
  | Downloading({meta: meta, progress: option<progress<download>>})
  | Missing(string)
  | Ready({meta: meta, src: string})

let share = ({done, total}: progress<'state>) =>
  total > 0.0 ? Math.round(done /. total *. 100.0)->Float.toInt : 0

let said = (progress: option<progress<upload>>) =>
  switch progress {
  | Some({state: Sending} as progress) => `Uploading ${Int.toString(share(progress))}%`
  | Some({state: Offline}) => "Waiting for the network"
  | Some({state: Saving}) => "Saving"
  | Some({state: Retrying(_)}) => "Trying again"
  | Some({state: Stopped(reason)}) => `Stopped: ${reason}`
  | Some({state: Waiting}) | None => "Waiting"
  }

let ratio = (meta: meta) => `${Int.toString(meta.width)} / ${Int.toString(meta.height)}`

// An atom shrinks to its content, so a placeholder takes the image's own
// width, and the placement's when it has one.
let widthOf = (meta: meta, placement: Placement.t) =>
  switch placement.width {
  | Some(width) => width
  | None if meta.width > 0 => `${Int.toString(meta.width)}px`
  | None => "100%"
  }

let floated = (placement: Placement.t, className: string) =>
  switch placement.float {
  | Some(side) => `${className} image--${Placement.sideName(side)}`
  | None => className
  }

let draw = (image: t, ~placement: Placement.t) =>
  switch image {
  | Loading(_) => <span className={floated(placement, "image__placeholder")} />
  | Uploading({meta, src, progress}) =>
    <span className={floated(placement, "image__frame")} style={{width: ?placement.width}}>
      <img className="image" src alt={meta->Option.mapOr("", meta => meta.description)} />
      <span className="image__upload">
        <span className="image__state"> {React.string(said(progress))} </span>
        {switch progress {
        | Some({state: Sending} as progress) =>
          <span className="image__bar">
            <span className="image__sent" style={{width: `${Int.toString(share(progress))}%`}} />
          </span>
        | _ => React.null
        }}
      </span>
    </span>
  | Downloading({meta, progress}) =>
    <span
      className={floated(placement, "image__placeholder")}
      style={{aspectRatio: ratio(meta), width: widthOf(meta, placement), maxWidth: "100%"}}
    >
      {switch progress {
      | Some({state: Receiving | Checking} as progress) =>
        let shared = share(progress)
        // A circle of radius 15.915 is 100 long, so the dash is the share.
        <span className="image__download" role="progressbar" ariaValuenow={Int.toFloat(shared)}>
          <svg className="image__ring" viewBox="0 0 36 36">
            <circle className="image__track" cx="18" cy="18" r="15.915" />
            <circle
              className="image__received"
              cx="18"
              cy="18"
              r="15.915"
              strokeDasharray={`${Int.toString(shared)} 100`}
            />
          </svg>
          <span className="image__share"> {React.string(`${Int.toString(shared)}%`)} </span>
        </span>
      | _ => React.null
      }}
    </span>
  | Missing(_) =>
    <span className={floated(placement, "image__missing")}>
      {React.string("This image is not available.")}
    </span>
  | Ready({meta: {description}, src}) =>
    <img
      className={floated(placement, "image")} src alt=description style={{width: ?placement.width}}
    />
  }

@val @scope("document") external hasFocus: unit => bool = "hasFocus"
@send external click: Dom.element => unit = "click"
@get external chosen: {..} => Browser.fileList = "files"
@get external relatedTarget: ReactEvent.Focus.t => Nullable.t<Dom.element> = "relatedTarget"

let floats = [("left", Some(Placement.Left)), ("none", None), ("right", Some(Placement.Right))]
let sizes = [
  ("25%", Some("25%")),
  ("50%", Some("50%")),
  ("75%", Some("75%")),
  ("100%", Some("100%")),
  ("auto", None),
]

// The placement widget. It takes the focus when it opens and closes when
// the focus leaves it. A file picker takes the window's focus, not the
// widget's, so that blur leaves the widget open. Read-only, it shows the
// placement and changes nothing. A new file writes the use `src`.
module Widget = {
  @react.component
  let make = (
    ~src: string,
    ~placement: Placement.t,
    ~readonly: bool,
    ~onChange: Rule.change<string> => unit,
    ~onClose: unit => unit,
    ~replace: option<Browser.file => option<string>>,
  ) => {
    let root = React.useRef(Nullable.null)
    let picker = React.useRef(Nullable.null)
    React.useEffect0(() => {
      root.current->Nullable.toOption->Option.forEach(Browser.focus)
      None
    })
    let set = (next: Placement.t) =>
      if !readonly {
        onChange({placement: next})
      }
    let button = (label, ~pressed, ~onPress) =>
      <button
        key=label
        type_="button"
        ariaPressed={pressed ? #"true" : #"false"}
        onMouseDown={ReactEvent.Mouse.preventDefault}
        onClick={_ => onPress()}
      >
        {React.string(label)}
      </button>
    <div
      className="placement"
      ref={ReactDOM.Ref.domRef(root)}
      tabIndex={-1}
      onKeyDown={event =>
        if ReactEvent.Keyboard.key(event) == "Escape" {
          onClose()
        }}
      onBlur={event => {
        let inside = switch (
          root.current->Nullable.toOption,
          relatedTarget(event)->Nullable.toOption,
        ) {
        | (Some(root), Some(target)) => root->Browser.contains(target)
        | _ => false
        }
        if !inside && hasFocus() {
          onClose()
        }
      }}
    >
      <span className="placement__group">
        {floats
        ->Array.map(((label, float)) =>
          button(label, ~pressed=placement.float == float, ~onPress=() =>
            set({...placement, ?float})
          )
        )
        ->React.array}
      </span>
      <span className="placement__group">
        {sizes
        ->Array.map(((label, width)) =>
          button(label, ~pressed=placement.width == width, ~onPress=() =>
            set({...placement, ?width})
          )
        )
        ->React.array}
      </span>
      {switch readonly ? None : replace {
      | Some(replace) =>
        <span className="placement__group">
          {button("Replace…", ~pressed=false, ~onPress=() =>
            picker.current->Nullable.toOption->Option.forEach(click)
          )}
          <input
            ref={ReactDOM.Ref.domRef(picker)}
            type_="file"
            accept="image/*"
            hidden=true
            onChange={event => {
              ReactEvent.Form.target(event)
              ->chosen
              ->Browser.fromFiles
              ->Array.get(0)
              ->Option.flatMap(replace)
              ->Option.forEach(row => onChange({uses: Dict.fromArray([(src, row)])}))
            }}
          />
        </span>
      | None => React.null
      }}
    </div>
  }
}

// The drawing holds its row while it is mounted. While a new row loads, it
// keeps the image it drew last on screen.
let render = (~image: string => t, ~hold: string => unit => unit) =>
  (props: Rule.shown<string>) => {
    TiliaReact.useTilia()
    let row = Rule.use(props.atom, "src")
    React.useEffect1(() => row->Option.map(hold), [row])
    let current = row->Option.mapOr(Missing(""), image)
    let last = React.useRef(None)
    switch current {
    | Ready(_) => last.current = Some(current)
    | _ => ()
    }
    let shown = switch (current, last.current) {
    | (Loading(_), Some(ready)) => ready
    | _ => current
    }
    draw(shown, ~placement=props.placement)
  }

let pane = (~replace) =>
  (props: Rule.paned<string>) =>
    <Widget
      src={Rule.key(props.atom, "src")}
      placement=props.placement
      readonly={props.onChange->Option.isNone}
      onChange={change => props.onChange->Option.forEach(onChange => onChange(change))}
      onClose=props.onLeave
      replace
    />

// `image` gives the image of a row, read from tilia so that the drawing
// follows it, and `hold` keeps a row's image until the release it answers
// runs. `replace` keeps a file from the computer as a new image and
// answers the id of its row, or nothing when it does not take the file.
let rule = (
  ~image: string => t,
  ~hold: string => unit => unit,
  ~replace: option<Browser.file => option<string>>=?,
): Rule.rule<string> => {
  data: {parse: Rule.string, encode: text => String(text)},
  view: {render: render(~image, ~hold), pane: pane(~replace)},
}
