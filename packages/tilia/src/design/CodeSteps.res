open EpureVitest
open World

// Steps for Code.feature. A markdown field renders into jsdom with a host
// that keeps what it hears and colours code with a highlighter of its own.
// A `\n` in a scenario's text is a line break.

@set external setInnerHTML: (Dom.element, string) => unit = "innerHTML"
@get external className: Dom.element => string = "className"

@module("react-dom/client")
external hydrateRoot: (
  Dom.element,
  React.element,
  {"onRecoverableError": JsExn.t => unit},
) => ReactDOM.Client.Root.t = "hydrateRoot"

let unescaped = (text: string) => text->String.replaceAll("\\n", "\n")

// What React writes to the console while `run` runs.
let consoleErrors: (unit => unit) => array<string> = %raw(`run => {
  const errors = []
  const error = console.error
  console.error = (...args) => { errors.push(args.map(String).join(" ")) }
  try { run() } finally { console.error = error }
  return errors
}`)

let escaped = (code: string) =>
  code
  ->String.replaceAll("&", "&amp;")
  ->String.replaceAll("<", "&lt;")
  ->String.replaceAll(">", "&gt;")

// The host's highlighter: `return` is a keyword, and a name before a
// bracket is a function.
let colour = (code: string) =>
  escaped(code)->String.replaceRegExpBy0Unsafe(/\breturn\b|[A-Za-z_]\w*(?=\()/g, (
    ~match,
    ~offset as _,
    ~input as _,
  ) => {
    let kind = match == "return" ? "keyword" : "function"
    `<span class="token ${kind}">${match}</span>`
  })

let highlights: View.highlight = (~language, ~code, ~before as _, ~after as _) => Some({
  html: colour(code),
  attributes: Dict.fromArray([("class", "language-" ++ language)]),
})

let highlightsPython: View.highlight = (~language, ~code, ~before, ~after) =>
  language == "python" ? highlights(~language, ~code, ~before, ~after) : None

let marksPairs: View.highlight = (~language, ~code as _, ~before, ~after) =>
  switch (before, after) {
  | (None, None) => None
  | _ =>
    let pair = [before, Some(language), after]->Array.filterMap(x => x)->Array.join(" ")
    Some({attributes: Dict.fromArray([("data-pair", pair)])})
  }

// Replaces `removed` characters at an offset of a block's text with
// `inserted`, as the browser types: `beforeinput` comes with the range
// selected, then the text node there takes the change, the caret lands
// after it, and `input` follows.
let typeIn = (root: Dom.element, block: Dom.element, ~at, ~removed=0, inserted: string) => {
  let (node, offset) = Browser.pointAt(block, at)
  let place = (from, to) => {
    Browser.selectionIn(root)->Nullable.getUnsafe->Browser.place(node, from, node, to)
    dispatchOnDocument(event("selectionchange", {"bubbles": false}))
  }
  act(() => {
    root->Browser.focus
    place(offset, offset + removed)
  })
  act(() =>
    root->dispatchEvent(
      inputEvent(
        "beforeinput",
        {
          "inputType": "insertText",
          "data": Nullable.make(inserted),
          "bubbles": true,
          "cancelable": true,
        },
      ),
    )
  )
  act(() => {
    let data = Browser.raw(node)
    node->setNodeValue(
      data->String.slice(~start=0, ~end=offset) ++
      inserted ++
      data->String.slice(~start=offset + removed),
    )
    let after = offset + inserted->String.length
    place(after, after)
    root->dispatchEvent(event("input", {"bubbles": true}))
  })
}

// The editor's own spans in a code block: its language, its separator and
// its layer.
let own = (span: Dom.element) => span->className->String.startsWith("code__")

let spansOf = (element: Dom.element) => element->querySelectorAll("span")->elements

let holds = (element: Dom.element, ~kind, ~word) =>
  element
  ->spansOf
  ->Array.some(span => span->className == kind && span->textContent == word)

let text = (on: given, written: string, ~editable, ~highlight: option<View.highlight>) => {
  let received: ref<array<string>> = ref([])
  let editable = ref(editable)
  let held = ref(unescaped(written))
  let element = markdown =>
    <MarkdownField
      markdown
      pause=0
      editable=editable.contents
      ?highlight
      onChange={markdown => received := received.contents->Array.concat([markdown])}
    />
  let container = createElement("div")
  appendToBody(container)
  let root = ReactDOM.Client.createRoot(container)
  act(() => root->ReactDOM.Client.Root.render(element(unescaped(written))))
  on.test.onTestFinished(_ => act(() => root->ReactDOM.Client.Root.unmount()))

  let editor = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(editor) => editor
    | None => panic("No markdown field is drawn")
    }
  let code = (index: int) =>
    switch editor()->querySelectorAll("pre.code")->elements->Array.get(index - 1) {
    | Some(block) => block
    | None => panic(`The field draws no code block ${Int.toString(index)}`)
    }
  let layer = (index: int) =>
    switch code(index)->querySelector(".code__layer")->Nullable.toOption {
    | Some(layer) => layer
    | None => panic(`Code block ${Int.toString(index)} holds no layer`)
    }
  let languageOf = (block: Dom.element) =>
    switch block->querySelector(".code__language")->Nullable.toOption {
    | Some(field) => Browser.plainText(field)
    | None => panic("A code block draws no language")
    }

  on.step("the person types {string} at the end of code block {number}", (
    typed: string,
    index: int,
  ) => {
    let block = code(index)
    typeIn(editor(), block, ~at=Browser.plainText(block)->String.length, typed)
  })
  on.step("the person types {string} at the start of the code of code block {number}", (
    typed: string,
    index: int,
  ) => {
    let block = code(index)
    typeIn(editor(), block, ~at=languageOf(block)->String.length + 1, typed)
  })
  on.step("the person changes the language of code block {number} to {string}", (
    index: int,
    language: string,
  ) => {
    let block = code(index)
    typeIn(editor(), block, ~at=0, ~removed=languageOf(block)->String.length, language)
  })
  on.step("the host gives the text {string}", (markdown: string) => {
    held := unescaped(markdown)
    act(() => root->ReactDOM.Client.Root.render(element(held.contents)))
  })
  on.step("the host turns the edit off", () => {
    editable := false
    act(() => root->ReactDOM.Client.Root.render(element(held.contents)))
  })

  on.step("the host receives {string}", (markdown: string) =>
    expect(received.contents->Array.at(-1)).toEqual(Some(unescaped(markdown)))
  )
  on.step("code block {number} holds no span", (index: int) =>
    expect(code(index)->spansOf->Array.filter(span => !own(span))->Array.length).toBe(0)
  )
  on.step("code block {number} holds no span outside its layer", (index: int) => {
    let block = code(index)
    let layer = layer(index)
    expect(
      block
      ->spansOf
      ->Array.filter(span => !own(span) && !(layer->Browser.contains(span)))
      ->Array.length,
    ).toBe(0)
  })
  on.step("code block {number} holds no layer", (index: int) =>
    expect(code(index)->querySelector(".code__layer")->Nullable.toOption).toEqual(None)
  )
  on.step("code block {number} holds a span of class {string} with {string}", (
    index: int,
    kind: string,
    word: string,
  ) => expect(holds(code(index), ~kind, ~word)).toBe(true))
  on.step("the layer of code block {number} holds a span of class {string} with {string}", (
    index: int,
    kind: string,
    word: string,
  ) => expect(holds(layer(index), ~kind, ~word)).toBe(true))
  on.step("code block {number} holds {string} one time", (index: int, part: string) =>
    expect(code(index)->textContent->String.split(part)->Array.length - 1).toBe(1)
  )
  on.step("code block {number} has class {string}", (index: int, name: string) =>
    expect(code(index)->className).toBe(name)
  )
  on.step("code block {number} has attribute {string} with {string}", (
    index: int,
    name: string,
    value: string,
  ) => expect(code(index)->getAttribute(name)->Nullable.toOption).toEqual(Some(value)))
  on.step("code block {number} has no attribute {string}", (index: int, name: string) =>
    expect(code(index)->getAttribute(name)->Nullable.toOption).toEqual(None)
  )
  on.step("code block {number} is highlighted", (index: int) =>
    expect(code(index)->getAttribute("data-highlighted")->Nullable.toOption).toEqual(Some(""))
  )
  on.step("code block {number} is not highlighted", (index: int) =>
    expect(code(index)->getAttribute("data-highlighted")->Nullable.toOption).toEqual(None)
  )
  on.step("the layer of code block {number} is inert", (index: int) =>
    expect(layer(index)->getAttribute("inert")->Nullable.toOption).toEqual(Some(""))
  )
  on.step("the layer of code block {number} is hidden from a screen reader", (index: int) =>
    expect(layer(index)->getAttribute("aria-hidden")->Nullable.toOption).toEqual(Some("true"))
  )
  on.step("the layer of code block {number} has the text {string}", (index: int, shown: string) =>
    expect(layer(index)->textContent).toBe(unescaped(shown))
  )
  on.step("the caret is after {string} in code block {number}", (before: string, index: int) => {
    let block = code(index)
    let shown = Browser.plainText(block)
    let at = switch shown->String.indexOf(before) {
    | -1 => panic(`Code block ${Int.toString(index)} shows no "${before}"`)
    | at => at + before->String.length
    }
    expect(caretIn(block)).toEqual(
      Some(shown->String.slice(~start=0, ~end=at) ++ caret ++ shown->String.slice(~start=at)),
    )
  })
  on.step("the page takes the server's HTML with no error", () => {
    let markdown = unescaped(written)
    let page = createElement("div")
    appendToBody(page)
    page->setInnerHTML(ReactDOMServer.renderToString(element(markdown)))
    let recovered = []
    let hydrated = ref(None)
    let logged = consoleErrors(() =>
      act(
        () =>
          hydrated :=
            Some(
              hydrateRoot(
                page,
                element(markdown),
                {
                  "onRecoverableError": error =>
                    recovered->Array.push(JsExn.message(error)->Option.getOr("A hydration error")),
                },
              ),
            ),
      )
    )
    on.test.onTestFinished(_ =>
      hydrated.contents->Option.forEach(root => act(() => root->ReactDOM.Client.Root.unmount()))
    )
    expect(recovered->Array.concat(logged)).toEqual([])
  })
}

let host = (on: given, ~highlight) => {
  on.step("a text {string} to read", (written: string) =>
    text(on, written, ~editable=false, ~highlight=Some(highlight))
  )
  on.step("a text {string}", (written: string) =>
    text(on, written, ~editable=true, ~highlight=Some(highlight))
  )
}

given1("a text {string} to read", (on, written: string) =>
  text(on, written, ~editable=false, ~highlight=None)
)
given("a host that highlights code", on => host(on, ~highlight=highlights))
given("a host that highlights only python", on => host(on, ~highlight=highlightsPython))
given("a host that marks pairs", on => host(on, ~highlight=marksPairs))
