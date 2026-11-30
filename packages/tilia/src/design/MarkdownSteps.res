open EpureVitest
open World

// Steps for Markdown.feature. The field renders into jsdom with a host
// that keeps what it hears, and the acts go through the DOM. A `\n` in a
// scenario's text is a line break.

@module("vitest") @scope("vi") external useFakeTimers: unit => unit = "useFakeTimers"
@module("vitest") @scope("vi") external useRealTimers: unit => unit = "useRealTimers"
@module("vitest") @scope("vi") external advanceTimersByTime: int => unit = "advanceTimersByTime"

let unescaped = (text: string) => text->String.replaceAll("\\n", "\n")

// Text typed in an empty paragraph, as the browser writes it: the letters
// take the place of what the paragraph held, with the caret after them.
let fill: (Dom.element, string) => unit = %raw(`(block, text) => {
  block.textContent = text
  const selection = document.getSelection()
  selection.collapse(block.firstChild, text.length)
}`)

// The place right after `before` in the text an editor shows.
let after = (root: Dom.element, before: string) => {
  let shown = Browser.plainText(root)
  switch shown->String.indexOf(before) {
  | -1 => panic(`The editor shows no "${before}"`)
  | at => (shown, at + before->String.length)
  }
}

let typeAfter = (root: Dom.element, text: string, ~before: string) => {
  let (shown, at) = after(root, before)
  switch (shown, root->querySelector("p")->Nullable.toOption) {
  | ("", Some(block)) =>
    let input = (name, data) =>
      root->dispatchEvent(
        inputEvent(
          name,
          {"inputType": "insertText", "data": data, "bubbles": true, "cancelable": true},
        ),
      )
    act(() => input("beforeinput", Nullable.make(text)))
    act(() => {
      fill(block, text)
      dispatchOnDocument(event("selectionchange", {"bubbles": false}))
      input("input", Nullable.null)
    })
  | _ =>
    typeInto(
      root,
      shown->String.slice(~start=0, ~end=at) ++ text ++ caret ++ shown->String.slice(~start=at),
    )
  }
}

let clickAfter = (root: Dom.element, before: string) => {
  let (_, at) = after(root, before)
  act(() => {
    root->Browser.focus
    let (node, offset) = Browser.pointAt(root, at)
    Browser.selectionIn(root)->Nullable.getUnsafe->Browser.place(node, offset, node, offset)
    dispatchOnDocument(event("selectionchange", {"bubbles": false}))
  })
}

// A field the steps draw, and the host's blocks it draws with. `mount`
// draws it again from the start with other blocks, since a field reads its
// blocks once.
type field = {editor: unit => Dom.element, mount: array<Blocks.t> => unit}

let field = (on: given, written: string, ~pause, ~editable=true): field => {
  if pause > 0 {
    useFakeTimers()
    on.test.onTestFinished(_ => useRealTimers())
  }
  let received: ref<array<string>> = ref([])
  let blocks = ref([])
  let mounts = ref(0)
  let held = ref(unescaped(written))
  let editable = ref(editable)
  let element = markdown =>
    <MarkdownField
      key={Int.toString(mounts.contents)}
      markdown
      pause
      editable=editable.contents
      options={blocks: blocks.contents}
      onChange={markdown => received := received.contents->Array.concat([markdown])}
    />
  let container = createElement("div")
  appendToBody(container)
  let root = ReactDOM.Client.createRoot(container)
  act(() => root->ReactDOM.Client.Root.render(element(held.contents)))
  on.test.onTestFinished(_ => act(() => root->ReactDOM.Client.Root.unmount()))

  let editor = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(editor) => editor
    | None => panic("No markdown field is drawn")
    }
  on.step("the person types {string} after {string}", (text: string, before: string) =>
    typeAfter(editor(), text, ~before)
  )
  on.step("the person clicks after {string}", (before: string) => clickAfter(editor(), before))
  on.step("the person clicks in the field", () => act(() => editor()->Browser.focus))
  on.step("the host gives the field {string}", (markdown: string) => {
    held := unescaped(markdown)
    act(() => root->ReactDOM.Client.Root.render(element(held.contents)))
  })
  on.step("the host turns the edit off", () => {
    editable := false
    act(() => root->ReactDOM.Client.Root.render(element(held.contents)))
  })
  on.step("{number} ms pass", (time: int) => act(() => advanceTimersByTime(time)))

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
  on.step("the field takes no caret", () =>
    expect(editor()->getAttribute("contenteditable")->Nullable.toOption).toEqual(Some("false"))
  )
  on.step("the field shows {number} empty paragraphs", (count: int) =>
    expect(
      editor()
      ->querySelectorAll("p")
      ->elements
      ->Array.filter(block => block->textContent == "")
      ->Array.length,
    ).toBe(count)
  )
  on.step("the caret is in an empty paragraph", () => {
    let root = editor()
    let inBlock =
      Browser.selectionIn(root)
      ->Nullable.toOption
      ->Option.flatMap(chosen => chosen->Browser.anchorNode->Nullable.toOption)
      ->Option.mapOr(false, node =>
        root->querySelectorAll("p")->elements->Array.some(block => block->Browser.contains(node))
      )
    expect((inBlock, Browser.plainText(root))).toEqual((true, ""))
  })
  on.step("the caret reads {string}", (text: string) =>
    expect(caretIn(editor())).toEqual(Some(text))
  )
  {
    editor,
    mount: drawn => {
      blocks := drawn
      mounts := mounts.contents + 1
      act(() => root->ReactDOM.Client.Root.render(element(held.contents)))
    },
  }
}

given1("a markdown field {string}", (on, written: string) => field(on, written, ~pause=0)->ignore)
given2("a markdown field {string} that pauses {number} ms", (on, written: string, pause: int) =>
  field(on, written, ~pause)->ignore
)
