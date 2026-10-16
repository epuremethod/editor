// What the steps of Atoms.feature and Conflict.feature share: the DOM and
// React bindings, the notation of their tables, and the host's rules. The
// image rule runs over a fake loader that reads a tilia table of records
// and remembers each run, and a fake host that keeps a file as the record
// with the file's title.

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

type blockRow = {block: string, text: string}
type atomRow = {atom: string, rule: string, source: string, param?: string}
type recordRow = {
  record: string,
  title: string,
  description: string,
  width: string,
  height: string,
  bytes: string,
}
type liveRow = {atom: string, live: string}
type runRow = {atom: string, source: string, previous: string}
type idRow = {atom: string}

type record = {
  title: string,
  description: string,
  width: int,
  height: int,
  mutable bytes: string,
}
type run = {atom: string, source: string, previous: string}

let caret = "║"

let paramOf = (written: string): dict<string> =>
  written
  ->String.split(", ")
  ->Array.filter(pair => pair != "")
  ->Array.map(pair =>
    switch pair->String.indexOf("=") {
    | -1 => panic(`A param is key=value pairs, not ${pair}`)
    | at => (pair->String.slice(~start=0, ~end=at), pair->String.slice(~start=at + 1))
    }
  )
  ->Dict.fromArray

let sorted = (param: dict<string>) =>
  param->Dict.toArray->Array.toSorted(((a, _), (b, _)) => String.compare(a, b))

let atomsOf = (table): array<Section.atom> =>
  toRecords(table)->Array.map((row: atomRow): Section.atom => {
    id: row.atom,
    text: row.rule ++ "\n" ++ row.source,
    param: paramOf(row.param->Option.getOr("")),
  })

let blocksOf = (table): array<Section.block> =>
  toRecords(table)->Array.map((row: blockRow) => (
    row.block,
    row.text->String.replace(caret, ""),
  ))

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

let math: Rule.t = Rule.make({
  param: Rule.raw,
  first: atom => atom,
  render: (atom, ~param as _, ~display as _) =>
    <span className="math"> {React.string(atom.text)} </span>,
})

// The rules a scenario's host gives, over its records. The test editor
// holds the callbacks of the editor last opened.
let rules = (
  ~records: dict<record>,
  ~runs: array<run>,
  ~opened: ref<option<(Rule.change => unit, unit => unit)>>,
) => {
  let loader = (atom: Rule.atom, previous: Image.t, set: Image.t => unit) => {
    let text = atom.text
    runs->Array.push({atom: atom.id, source: text, previous: shown(previous)})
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

  let base = Image.rule(~loader, ~replace)
  let image = Rule.make({
    ...base,
    editor: (live, ~param, ~readonly, ~onChange, ~onClose) => {
      opened := Some((onChange, onClose))
      switch base.editor {
      | Some(editor) => editor(live, ~param, ~readonly, ~onChange, ~onClose)
      | None => React.null
      }
    },
  })
  Dict.fromArray([("math", math), ("image", image)])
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
