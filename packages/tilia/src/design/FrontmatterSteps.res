open EpureVitest
open World
open Editor

// Steps for Frontmatter.feature. The notes are an engine with the parser
// of the host's settings, and a host that keeps what it hears. A field
// renders into jsdom, and the acts on it go through the DOM. A `\n` in a
// scenario's text is a line break.

@module("vitest") @scope("vi") external useFakeTimers: unit => unit = "useFakeTimers"
@module("vitest") @scope("vi") external useRealTimers: unit => unit = "useRealTimers"
@module("vitest") @scope("vi") external advanceTimersByTime: int => unit = "advanceTimersByTime"
@module("@epure/vitest")
external given3: (string, (given, 'a, 'b, 'c) => 'r) => unit = "Given"

let unescaped = MarkdownSteps.unescaped

type settings = {chapter: float, revised?: bool}

// The host's parser: a chapter, which is a number, and whether the notes
// are revised.
let parse = (json: JSON.t): option<settings> =>
  switch json {
  | Object(fields) =>
    switch (fields->Dict.get("chapter"), fields->Dict.get("revised")) {
    | (Some(Number(chapter)), Some(Boolean(revised))) => Some({chapter, revised})
    | (Some(Number(chapter)), None) => Some({chapter: chapter})
    | _ => None
    }
  | _ => None
  }

type row = {key: string, value: string}

// A value as a table writes it: a number, true, false, or a text.
let valueOf = (written: string): JSON.t =>
  switch Frontmatter.json.read(written) {
  | Some((Number(_) | Boolean(_)) as value) => value
  | _ => String(written)
  }
let fieldsOf = (table): dict<JSON.t> =>
  toRecords(table)->Array.map((row: row) => (row.key, valueOf(row.value)))->Dict.fromArray

// The host's encoder: one `key = value` on each line. It writes over the
// old text, so a line whose value stays keeps its bytes.
let pair = /^(\w+) = (.*)$/
let spelt = (value: JSON.t) =>
  switch value {
  | String(text) => text
  | other => JSON.stringify(other)
  }
let keyOf = (line: string) =>
  RegExp.exec(pair, line)->Option.flatMap(found => found->Array.getUnsafe(1))
let lines: Frontmatter.encoder = {
  read: text => {
    let fields = Dict.make()
    let read = ref(true)
    text
    ->String.split("\n")
    ->Array.forEach(line =>
      switch RegExp.exec(pair, line) {
      | Some(found) =>
        switch (found->Array.getUnsafe(1), found->Array.getUnsafe(2)) {
        | (Some(key), Some(value)) => fields->Dict.set(key, valueOf(value))
        | _ => ()
        }
      | None => read := false
      }
    )
    read.contents ? Some(Object(fields)) : None
  },
  write: (value, ~over) => {
    let fields = switch value {
    | Object(fields) => fields
    | _ => Dict.make()
    }
    let old = over == "" ? [] : over->String.split("\n")
    let kept = old->Array.filterMap(line =>
      switch keyOf(line) {
      | Some(key) => fields->Dict.get(key)->Option.map(value => `${key} = ${spelt(value)}`)
      | None => Some(line)
      }
    )
    let held = old->Array.filterMap(keyOf)
    let added =
      fields
      ->Dict.toArray
      ->Array.filterMap(((key, value)) =>
        held->Array.includes(key) ? None : Some(`${key} = ${spelt(value)}`)
      )
    [...kept, ...added]->Array.join("\n")
  },
}

let setValue: (Dom.element, string) => unit = %raw(`(input, text) => {
  Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set.call(input, text)
  input.dispatchEvent(new Event("input", {bubbles: true}))
}`)
@send external click: Dom.element => unit = "click"
@send external closest: (Dom.element, string) => Nullable.t<Dom.element> = "closest"
@get external disabled: Dom.element => bool = "disabled"
@get external checked: Dom.element => bool = "checked"
@get external tagName: Dom.element => string = "tagName"

// A host that reads tilia and sets its own state at mount, as minidoc's
// drawer does: the state moves the fields into a place the host found once
// drawn, so they mount again there.
module Redraws = {
  @react.component
  let make = (~engine: Markdown.t<settings>) => {
    TiliaReact.useTilia()
    let (drawn, setDrawn) = React.useState(() => false)
    React.useEffect0(() => {
      setDrawn(_ => true)
      None
    })
    let place = React.useRef(Nullable.null)
    let fields = <div> <FrontFields engine /> </div>
    <>
      <div ref={ReactDOM.Ref.domRef(place)} />
      {switch (drawn, place.current->Nullable.toOption) {
      | (true, Some(place)) => ReactDOM.createPortal(fields, place)
      | _ => fields
      }}
    </>
  }
}

type how = {
  pause: int,
  parser: bool,
  encoder?: Frontmatter.encoder,
  default?: dict<JSON.t>,
  // Draws a field: over the notes, or with a text of its own.
  drawn: option<[#over | #own | #host]>,
  fields: bool,
  editable: bool,
}
let plain = {pause: 0, parser: true, drawn: None, fields: true, editable: true}

// The host's blocks: `$S^1$` is an atom of format `latex`, drawn as math.
let options: Markdown.options = {
  blocks: [
    {
      formats: ["latex"],
      notations: [{format: "latex", start: "$", end: "$"}],
      rules: rules(~records=Dict.make(), ~paned=ref(None))
      ->Dict.toArray
      ->Array.filter(((format, _)) => format == "latex")
      ->Dict.fromArray,
    },
  ],
}

let opens = (on: given, written: string, how: how) => {
  if how.pause > 0 {
    useFakeTimers()
    on.test.onTestFinished(_ => useRealTimers())
  }
  let received: ref<array<string>> = ref([])
  let hears = markdown => received := received.contents->Array.concat([markdown])
  let notes: option<Markdown.t<settings>> = how.drawn == Some(#own)
    ? None
    : Some(
        Markdown.make(
          ~markdown=unescaped(written),
          ~onChange=hears,
          ~options,
          ~pause=how.pause,
          ~encoder=?how.encoder,
          ~front=?how.parser ? Some(parse) : None,
          ~default=?how.default->Option.map(Obj.magic),
        ),
      )
  notes->Option.forEach(notes => on.test.onTestFinished(_ => notes.close()))
  let engine = () => notes->Option.getOrThrow
  let front = (): option<dict<JSON.t>> => engine().front.value->Option.map(Obj.magic)

  let container = createElement("div")
  let element = markdown =>
    switch notes {
    | Some(engine) if how.drawn == Some(#host) => <Redraws engine />
    | Some(engine) => <MarkdownField engine fields=how.fields editable=how.editable />
    | None => <MarkdownField markdown options pause=how.pause onChange=hears editable=how.editable />
    }
  let root = how.drawn->Option.map(_ => {
    appendToBody(container)
    let root = ReactDOM.Client.createRoot(container)
    act(() => root->ReactDOM.Client.Root.render(element(unescaped(written))))
    on.test.onTestFinished(_ => act(() => root->ReactDOM.Client.Root.unmount()))
    root
  })
  // A line of the frontmatter is an editor too: the text's editor is the
  // one outside the fields.
  let outsideFields = element => element->closest("[data-front]")->Nullable.isNullable
  let editor = () =>
    switch container
    ->querySelectorAll("[data-editor]")
    ->elements
    ->Array.find(outsideFields) {
    | Some(editor) => editor
    | None => panic("No markdown field is drawn")
    }
  let labels = () => container->querySelectorAll("[data-front]")->elements
  let label = name =>
    switch labels()->Array.find(label =>
      label->getAttribute("data-front")->Nullable.toOption == Some(name)
    ) {
    | Some(label) => label
    | None => panic(`No field "${name}" shows`)
    }
  let control = name =>
    switch label(name)->querySelector("input, pre")->Nullable.toOption {
    | Some(control) => control
    | None => panic(`The field "${name}" has no control`)
    }
  let kindOf = name => label(name)->getAttribute("data-kind")->Nullable.toOption
  let lines = name => label(name)->querySelectorAll("[data-editor]")->elements
  let line = name =>
    switch lines(name)->Array.get(0) {
    | Some(line) => line
    | None => panic(`The field "${name}" has no line`)
    }
  let lineWith = (name, text) =>
    switch lines(name)->Array.find(line => Browser.plainText(line)->String.includes(text)) {
    | Some(line) => line
    | None => panic(`The field "${name}" shows no "${text}"`)
    }
  let item = (name, index) =>
    switch lines(name)->Array.get(index - 1) {
    | Some(line) => line
    | None => panic(`The field "${name}" has no item ${Int.toString(index)}`)
    }
  // The caret at `at` in a line, as the shown text counts.
  let placeAt = (line, at) =>
    act(() => {
      line->Browser.focus
      let (node, offset) = Browser.pointAt(line, at)
      Browser.selectionIn(line)->Nullable.getUnsafe->Browser.place(node, offset, node, offset)
      dispatchOnDocument(event("selectionchange", {"bubbles": false}))
    })
  let press = (line, key, inputType) => {
    act(() =>
      line->dispatchEvent(
        keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
      )
    )
    act(() =>
      line->dispatchEvent(
        inputEvent(
          "beforeinput",
          {"inputType": inputType, "data": Nullable.null, "bubbles": true, "cancelable": true},
        ),
      )
    )
  }
  let enter = line => press(line, "Enter", "insertParagraph")
  let backspace = line => press(line, "Backspace", "deleteContentBackward")
  // The line that holds the caret.
  let focused = () =>
    switch activeElement
    ->Nullable.toOption
    ->Option.flatMap(element => element->closest("[data-editor]")->Nullable.toOption) {
    | Some(line) => line
    | None => panic("No line holds the caret")
    }

  let sets = (key: string, json: JSON.t) =>
    act(() => front()->Option.getOrThrow->Dict.set(key, json))
  on.step("the host sets {string} to true", (key: string) => sets(key, Boolean(true)))
  on.step("the host sets {string} to false", (key: string) => sets(key, Boolean(false)))
  on.step("the host sets {string} to {number}", (key: string, number: float) =>
    sets(key, Number(number))
  )
  on.step("the host gives the notes {string}", (markdown: string) =>
    act(() => engine().land(unescaped(markdown)))
  )
  on.step("the host gives the notes {string} over {string}", (markdown: string, base: string) =>
    act(() => engine().land(unescaped(markdown), ~base=unescaped(base)))
  )
  on.step("the host asks for the text at once", () => act(() => engine().flush()))
  on.step("the host closes the notes", () => act(() => engine().close()))
  on.step("the host gives the field {string}", (markdown: string) =>
    act(() => root->Option.getOrThrow->ReactDOM.Client.Root.render(element(unescaped(markdown))))
  )
  on.step("{number} ms pass", (time: int) => act(() => advanceTimersByTime(time)))
  on.step("the person types {string} after {string}", (text: string, before: string) =>
    MarkdownSteps.typeAfter(editor(), text, ~before)
  )
  on.step("the person types {string} after {string} in the field {string}", (
    text: string,
    before: string,
    name: string,
  ) => MarkdownSteps.typeAfter(lineWith(name, before), text, ~before))
  on.step("the person types {string}", (text: string) => {
    let line = focused()
    switch (Browser.plainText(line), line->querySelector("span")->Nullable.toOption) {
    | ("", Some(block)) =>
      // An empty line holds no text node to type in: the browser writes
      // the letters in its block.
      let input = (name, data) =>
        line->dispatchEvent(
          inputEvent(
            name,
            {"inputType": "insertText", "data": data, "bubbles": true, "cancelable": true},
          ),
        )
      act(() => input("beforeinput", Nullable.make(text)))
      act(() => {
        MarkdownSteps.fill(block, text)
        dispatchOnDocument(event("selectionchange", {"bubbles": false}))
        input("input", Nullable.null)
      })
    | _ =>
      let shown = caretIn(line)->Option.getOr(Browser.plainText(line) ++ caret)
      typeInto(line, shown->String.replace(caret, text ++ caret))
    }
  })
  on.step("the person presses Enter after {string} in the field {string}", (
    before: string,
    name: string,
  ) => {
    let line = lineWith(name, before)
    let shown = Browser.plainText(line)
    placeAt(line, shown->String.indexOf(before) + before->String.length)
    enter(line)
  })
  on.step("the person presses Backspace before {string} in the field {string}", (
    before: string,
    name: string,
  ) => {
    let line = lineWith(name, before)
    placeAt(line, Browser.plainText(line)->String.indexOf(before))
    backspace(line)
  })
  on.step("the person presses Backspace in item {number} of the field {string}", (
    index: int,
    name: string,
  ) => {
    let line = item(name, index)
    placeAt(line, 0)
    backspace(line)
  })
  on.step("the person writes {string} in the field {string}", (text: string, name: string) =>
    switch kindOf(name) {
    | Some("text") => typeInto(line(name), unescaped(text) ++ caret)
    | _ => act(() => setValue(control(name), unescaped(text)))
    }
  )
  on.step("the person chooses {string} in the field {string}", (text: string, name: string) =>
    act(() => setValue(control(name), text))
  )
  on.step("the person ticks the field {string}", (name: string) =>
    act(() => control(name)->click)
  )

  // A reader of one setting, and how many times it ran after its first run.
  let readers: dict<ref<int>> = Dict.make()
  on.step("a reader of {string}", (key: string) => {
    let count = ref(-1)
    readers->Dict.set(key, count)
    let stops = Tilia.observe(() => {
      front()->Option.flatMap(fields => fields->Dict.get(key))->ignore
      count := count.contents + 1
    })
    on.test.onTestFinished(_ => stops())
  })
  on.step("the reader of {string} ran {number} times", (key: string, times: int) =>
    expect((readers->Dict.getUnsafe(key)).contents).toBe(times)
  )

  let reads = table => expect(front()).toEqual(Some(fieldsOf(table)))
  on.step("the settings read", reads)
  on.step("the value reads", reads)
  on.step("the notes have no settings", () => expect(front()).toEqual(None))
  on.step("the host receives {string}", (markdown: string) =>
    expect(received.contents->Array.at(-1)).toEqual(Some(unescaped(markdown)))
  )
  on.step("the host receives nothing", () => expect(received.contents).toEqual([]))
  on.step("the host received {number} texts", (count: int) =>
    expect(received.contents->Array.length).toBe(count)
  )
  on.step("the field reads {string}", (text: string) =>
    expect(Browser.plainText(editor())).toBe(text)
  )
  on.step("the field shows no field of the frontmatter", () =>
    expect(labels()->Array.length).toBe(0)
  )
  on.step("the field shows the fields", table => {
    let kind = label =>
      switch label->getAttribute("data-kind")->Nullable.toOption {
      | Some("box") => "yes or no"
      | Some("source") => "YAML"
      | Some(kind) => kind
      | None => ""
      }
    let shown = label => {
      let name = label->getAttribute("data-front")->Nullable.toOption->Option.getOr("")
      let value = switch kind(label) {
      | "text" => Browser.plainText(line(name))
      | "list" => lines(name)->Array.map(Browser.plainText)->Array.join("\n")
      | "yes or no" => control(name)->checked ? "yes" : "no"
      | "YAML" => control(name)->textContent
      | _ => control(name)->value
      }
      (name, kind(label), value)
    }
    expect(labels()->Array.map(shown)).toEqual(
      toRecords(table)->Array.map((row: {"key": string, "kind": string, "value": string}) => (
        row["key"],
        row["kind"],
        unescaped(row["value"]),
      )),
    )
  })
  on.step("the field {string} draws the math {string}", (name: string, value: string) =>
    expect(
      label(name)
      ->querySelectorAll(".math")
      ->elements
      ->Array.map(math => math->textContent->String.trim),
    ).toEqual([value])
  )
  on.step("the field {string} is read-only", (name: string) =>
    switch kindOf(name) {
    | Some("text" | "list") =>
      expect(
        lines(name)->Array.some(line =>
          line->getAttribute("contenteditable")->Nullable.toOption == Some("true")
        ),
      ).toBe(false)
    | _ =>
      let control = control(name)
      expect(control->tagName == "PRE" || control->readOnly || control->disabled).toBe(true)
    }
  )
}

given1("notes {string}", (on, written: string) => opens(on, written, plain))
given2("notes {string} that pause {number} ms", (on, written: string, pause: int) =>
  opens(on, written, {...plain, pause})
)
given2("notes {string} with the default settings", (on, written: string, table) =>
  opens(on, written, {...plain, default: fieldsOf(table)})
)
given1("notes {string} with the host's encoder", (on, written: string) =>
  opens(on, written, {...plain, encoder: lines})
)
given1("a markdown text {string}", (on, written: string) =>
  opens(on, written, {...plain, parser: false})
)
given1("a markdown field over notes {string}", (on, written: string) =>
  opens(on, written, {...plain, drawn: Some(#over)})
)
given2("a markdown field over notes {string} that pause {number} ms", (
  on,
  written: string,
  pause: int,
) => opens(on, written, {...plain, drawn: Some(#over), pause})
)
given1("a markdown field over notes {string} with its fields off", (on, written: string) =>
  opens(on, written, {...plain, drawn: Some(#over), fields: false})
)
given2("a markdown field over notes {string} with the default settings", (
  on,
  written: string,
  table,
) => opens(on, written, {...plain, drawn: Some(#over), default: fieldsOf(table)})
)
given1("a markdown field {string}", (on, written: string) =>
  opens(on, written, {...plain, drawn: Some(#own)})
)
given1("a markdown field {string} that the person may only read", (on, written: string) =>
  opens(on, written, {...plain, drawn: Some(#own), editable: false})
)
given1("fields over notes {string} in a host that draws again at mount", (on, written: string) =>
  opens(on, written, {...plain, drawn: Some(#host)})
)
