// What the steps of Atoms.feature and Conflict.feature share: the DOM and
// React bindings, the notation of their tables, and the host's rules. The
// image rule runs over a fake loader that reads a tilia table of records
// and remembers each run, and a fake host that keeps a file as the record
// with the file's title. The exercise rule edits its atom in place.

open EpureVitest
open Editor

%%raw("globalThis.IS_REACT_ACT_ENVIRONMENT = true")

// React's `act` with a callback that returns nothing: the work is flushed
// before it returns.
@module("react") external act: (unit => unit) => unit = "act"

@val @scope("document") external createElement: string => Dom.element = "createElement"
@val @scope(("document", "body")) external appendToBody: Dom.element => unit = "appendChild"
@send external querySelector: (Dom.element, string) => Nullable.t<Dom.element> = "querySelector"
@send external dispatchEvent: (Dom.element, Dom.event) => unit = "dispatchEvent"
@new external mouseEvent: (string, {"bubbles": bool}) => Dom.event = "MouseEvent"
@get external textContent: Dom.element => string = "textContent"
@get external alt: Dom.element => string = "alt"
@get @scope("style") external styleWidth: Dom.element => string = "width"
@send external querySelectorAll: (Dom.element, string) => Dom.nodeList = "querySelectorAll"
@val @scope("Array") external elements: Dom.nodeList => array<Dom.element> = "from"
@new external event: (string, {"bubbles": bool}) => Dom.event = "Event"
@new external file: (array<string>, string) => Browser.file = "File"
@get external name: Browser.file => string = "name"
@val @scope("Object")
external defineFiles: (Dom.element, @as("files") _, {"value": array<Browser.file>}) => unit =
  "defineProperty"
@new
external cancelableMouseEvent: (string, {"bubbles": bool, "cancelable": bool}) => Dom.event =
  "MouseEvent"
@new
external keyboardEvent: (
  string,
  {"key": string, "bubbles": bool, "cancelable": bool},
) => Dom.event = "KeyboardEvent"
@new
external inputEvent: (
  string,
  {"inputType": string, "data": Nullable.t<string>, "bubbles": bool, "cancelable": bool},
) => Dom.event = "InputEvent"
type transfer = {getData: string => string}
@val @scope("Object")
external defineTransfer: (Dom.event, @as("dataTransfer") _, {"value": transfer}) => unit =
  "defineProperty"
@val @scope("Object")
external defineClipboard: (Dom.event, @as("clipboardData") _, {"value": transfer}) => unit =
  "defineProperty"
@get external defaultPrevented: Dom.event => bool = "defaultPrevented"
@set external setSelectionRange: (Dom.element, int) => unit = "selectionStart"
@val @scope("document") external dispatchOnDocument: Dom.event => unit = "dispatchEvent"
type selection
@val @scope("document") external selection: unit => selection = "getSelection"
@send external selectAllChildren: (selection, Dom.element) => unit = "selectAllChildren"

// A field's value written as the browser writes it, past React's own
// setter, so that React sees the input that follows as a change.
type setter
type descriptor = {set: setter}
@val @scope("Object") external prototypeOf: Dom.element => {..} = "getPrototypeOf"
@val @scope("Object")
external descriptorOf: ({..}, @as("value") _) => descriptor = "getOwnPropertyDescriptor"
@send external callSetter: (setter, Dom.element, string) => unit = "call"
let writeValue = (field: Dom.element, value: string) =>
  descriptorOf(prototypeOf(field)).set->callSetter(field, value)

type blockRow = {block: string, text: string}
type atomRow = {atom: string, format: string, value: string, uses?: string, placement?: string}
type recordRow = {
  record: string,
  title: string,
  description: string,
  width: string,
  height: string,
  bytes: string,
}
type liveRow = {atom: string, live: string}
type runRow = {atom: string, use: string, previous: string}
type idRow = {atom: string}

type record = {
  title: string,
  description: string,
  width: int,
  height: int,
  mutable bytes: string,
}
type run = {atom: string, use: string, previous: string}

let caret = "║"

// Pairs as a table writes them, in order: `width=50%, rotate=90`.
let pairsOf = (written: string): array<(string, string)> =>
  written
  ->String.split(", ")
  ->Array.filter(pair => pair != "")
  ->Array.map(pair =>
    switch pair->String.indexOf("=") {
    | -1 => panic(`Pairs are key=value, not ${pair}`)
    | at => (pair->String.slice(~start=0, ~end=at), pair->String.slice(~start=at + 1))
    }
  )

// A placement as a table or a step writes it: a JSON object,
// `{"width": "50%"}`, or pairs, `width=50%, rotate=90`, where a whole number
// is a number.
let placementOf = (written: string): dict<JSON.t> =>
  switch written->String.startsWith("{") {
  | true =>
    switch JSON.parseOrThrow(written) {
    | Object(placement) => placement
    | _ => panic(`A placement is a JSON object, not ${written}`)
    }
  | false =>
    pairsOf(written)
    ->Array.map(((key, value)) => (
      key,
      switch Int.fromString(value) {
      | Some(number) if Int.toString(number) == value => JSON.Number(Int.toFloat(number))
      | _ => JSON.String(value)
      },
    ))
    ->Dict.fromArray
  }

let sorted = (entries: dict<'a>) =>
  entries->Dict.toArray->Array.toSorted(((a, _), (b, _)) => String.compare(a, b))

// A value as a table writes it: JSON when it starts with `{` or `[`, a
// string otherwise.
let valueOf = (written: string): JSON.t =>
  written->String.startsWith("{") || written->String.startsWith("[")
    ? JSON.parseOrThrow(written)
    : String(written)

// A value as a cell shows it: a string as it is, any other value as JSON.
let shownValue = (value: JSON.t) =>
  switch value {
  | String(text) => text
  | other => JSON.stringify(other)
  }

let atomsOf = (table): array<Section.atom> =>
  toRecords(table)->Array.map((row: atomRow): Section.atom => {
    id: row.atom,
    format: row.format,
    value: valueOf(row.value),
    placement: placementOf(row.placement->Option.getOr("")),
  })

// The uses a table gives each atom by slot, under the atom's key.
let usesOf = (table): array<Doc.use> =>
  toRecords(table)->Array.flatMap((row: atomRow) =>
    pairsOf(row.uses->Option.getOr(""))->Array.map(((slot, used)) => (
      row.atom ++ "." ++ slot,
      used,
    ))
  )

let blocksOf = (table): array<Section.block> =>
  toRecords(table)->Array.map((row: blockRow) => (row.block, row.text->String.replace(caret, "")))

let int = text =>
  switch Int.fromString(text) {
  | Some(value) => value
  | None => panic(`${text} is not a number`)
  }

let sized = (meta: Image.meta) =>
  `${meta.record}, ${Int.toString(meta.width)} × ${Int.toString(meta.height)}`

let shown = (image: Image.t) =>
  switch image {
  | Loading(record) => `Loading(${record})`
  | Uploading({meta: Some(meta)}) => `Uploading(${sized(meta)})`
  | Uploading({record}) => `Uploading(${record})`
  | Downloading({meta}) => `Downloading(${sized(meta)})`
  | Missing(id) => `Missing(${id})`
  | Ready({meta}) => `Ready(${sized(meta)})`
  }

// The rules a scenario's host gives, over its records. The test editor
// holds the callbacks of the editor last opened. `lives` holds each live
// atom as a cell shows it, by atom id, as the rules give it.
let rules = (
  ~records: dict<record>,
  ~runs: array<run>,
  ~opened: ref<option<(Rule.change<string> => unit, unit => unit)>>,
  ~lives: dict<string>,
) => {
  let latex = Rule.make({
    parse: Rule.string,
    encode: text => String(text),
    first: (atom, text) => {
      lives->Dict.set(atom.id, text)
      text
    },
    render: (_, ~value, ~placement as _, ~display as _) =>
      <span className="math"> {React.string(value)} </span>,
  })

  let loader = (atom: Rule.atom, _, previous: Image.t, set: Image.t => unit) => {
    let text = Rule.use(atom, "src")->Option.getOr("")
    runs->Array.push({atom: atom.id, use: text, previous: shown(previous)})
    switch records->Dict.get(text) {
    | None => set(Missing(text))
    | Some(found) =>
      let meta: Image.meta = {
        record: text,
        object: text,
        width: found.width,
        height: found.height,
        title: found.title,
        description: found.description,
      }
      switch found.bytes {
      | "device" => set(Ready({meta, src: "blob:" ++ text}))
      | "remote" => set(Downloading({meta, progress: None}))
      | _ => ()
      }
    }
  }

  let replace = (chosen: Browser.file) =>
    records
    ->Dict.toArray
    ->Array.find(((_, record)) => record.title == chosen->name)
    ->Option.map(((id, _)) => id)

  let shownLoader = (atom: Rule.atom, value, previous, set: Image.t => unit) =>
    loader(atom, value, previous, image => {
      lives->Dict.set(atom.id, shown(image))
      set(image)
    })
  let base = Image.rule(~loader=shownLoader, ~replace)
  let image = Rule.make({
    ...base,
    first: (atom, value) => {
      let image = base.first(atom, value)
      lives->Dict.set(atom.id, shown(image))
      image
    },
    editor: (atom, live, ~value, ~placement, ~readonly, ~onChange, ~onClose) => {
      opened := Some((onChange, onClose))
      switch base.editor {
      | Some(editor) => editor(atom, live, ~value, ~placement, ~readonly, ~onChange, ~onClose)
      | None => React.null
      }
    },
  })
  // An exercise with its box, `- [ ] text` or `- [x] text`, edited in place:
  // opened, the drawing turns into a checkbox and a field for its text.
  let exercise = Rule.make({
    parse: value =>
      switch value {
      | String(text) if text->String.startsWith("- [ ] ") =>
        Ok((false, text->String.slice(~start=6)))
      | String(text) if text->String.startsWith("- [x] ") =>
        Ok((true, text->String.slice(~start=6)))
      | _ => Error("An exercise starts with - [ ] or - [x]")
      },
    encode: ((done, text)) => String((done ? "- [x] " : "- [ ] ") ++ text),
    first: (_, value) => value,
    inPlace: true,
    render: (_, ~value as (done, text), ~placement as _, ~display as _) =>
      <span className="exercise">
        <span className="exercise__box"> {React.string(done ? "☑ " : "☐ ")} </span>
        <span className="exercise__text"> {React.string(text)} </span>
      </span>,
    editor: (_, _, ~value as (done, text), ~placement as _, ~readonly, ~onChange, ~onClose) => {
      opened :=
        Some((
          change => change.value->Option.forEach(text => onChange({value: (done, text)})),
          onClose,
        ))
      <span className="exercise exercise--editing">
        <input
          type_="checkbox"
          className="exercise__check"
          checked=done
          readOnly=readonly
          onChange={_ => onChange({value: (!done, text)})}
        />
        <input
          className="exercise__field"
          value=text
          readOnly=readonly
          onChange={event => onChange({value: (done, ReactEvent.Form.target(event)["value"])})}
        />
      </span>
    },
  })
  Dict.fromArray([("latex", latex), ("image", image), ("exercise", exercise)])
}

// The section a scenario gives, in the notation, with its caret.
let sectionOf = (table: array<array<string>>) =>
  Notation.read(
    toRecords(table)
    ->Array.map((row: blockRow) => `@${row.block} ${row.text->String.replace(caret, "|")}`)
    ->Array.join("\n"),
  ).doc

let recordsOf = (records: dict<record>, table: array<array<string>>) =>
  toRecords(table)->Array.forEach((row: recordRow) =>
    records->Dict.set(
      row.record,
      Tilia.tilia({
        title: row.title,
        description: row.description,
        width: int(row.width),
        height: int(row.height),
        bytes: row.bytes,
      }),
    )
  )

// Renders an element into a fresh container, unmounted when the test ends.
let render = (on: given, element: React.element) => {
  let container = createElement("div")
  appendToBody(container)
  let root = ReactDOM.Client.createRoot(container)
  act(() => root->ReactDOM.Client.Root.render(element))
  on.test.onTestFinished(_ => act(() => root->ReactDOM.Client.Root.unmount()))
  container
}
