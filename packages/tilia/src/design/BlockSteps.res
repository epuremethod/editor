open EpureVitest
open Editor
open World

// Steps for Block.feature. The block editor renders into jsdom with a host
// that keeps what it hears, and the acts go through the DOM.

let tagOf = (name: string): Block.tag =>
  switch name {
  | "span" => Span
  | "p" => P
  | "li" => Li
  | "h3" => H3
  | other => panic(`A block editor draws as no ${other}`)
  }

let editor = (on: given, written: string, ~tag: Block.tag, ~editable=true) => {
  let editable = ref(editable)
  let shown = ref(written->String.replace(caret, ""))
  let received: ref<array<string>> = ref([])
  let halves: ref<array<Block.halves>> = ref([])
  let backspaces = ref(0)
  let leaves = ref(0)
  let handle: React.ref<Nullable.t<Block.handle>> = React.createRef()

  let element = markdown => {
    shown := markdown
    <Block
      markdown
      tag
      editable=editable.contents
      onChange={markdown => received := received.contents->Array.concat([markdown])}
      onEnter={cut => halves := halves.contents->Array.concat([cut])}
      onBackspaceAtStart={() => backspaces := backspaces.contents + 1}
      onLeave={() => leaves := leaves.contents + 1}
      ref={Some(handle)}
    />
  }

  let container = createElement("div")
  appendToBody(container)
  let root = ReactDOM.Client.createRoot(container)
  act(() => root->ReactDOM.Client.Root.render(element(written->String.replace(caret, ""))))
  on.test.onTestFinished(_ => act(() => root->ReactDOM.Client.Root.unmount()))

  let editor = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(editor) => editor
    | None => panic("No block editor is drawn")
    }
  let focus = (at: Block.at) =>
    switch handle.current->Nullable.toOption {
    | Some({focus}) => act(() => focus(at))
    | None => panic("The block editor gives no handle")
    }

  let first = editor()

  switch written->String.indexOf(caret) {
  | -1 => ()
  | _ =>
    let {doc} = Notation.read(written->String.replace(caret, "|"), ~block=true)
    switch doc.selection {
    | Some({focus: {offset}}) => focus(At(offset))
    | None => panic(`The block editor ${written} holds no caret`)
    }
  }

  let key = (key: string) =>
    act(() =>
      editor()->dispatchEvent(
        keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
      )
    )
  let input = (inputType: string) =>
    act(() =>
      editor()->dispatchEvent(
        inputEvent(
          "beforeinput",
          {"inputType": inputType, "data": Nullable.null, "bubbles": true, "cancelable": true},
        ),
      )
    )

  on.step("the person types {string}", (text: string) => typeInto(editor(), text))
  on.step("the person presses {string}", (name: string) =>
    switch name {
    | "Enter" =>
      key("Enter")
      input("insertParagraph")
    | "Backspace" =>
      key("Backspace")
      input("deleteContentBackward")
    | other => key(other)
    }
  )
  on.step("the person selects {string}", (text: string) => {
    let root = editor()
    let start = switch Browser.plainText(root)->String.indexOf(text) {
    | -1 => panic(`The block editor shows no ${text}`)
    | start => start
    }
    let (anchor, anchorOffset) = Browser.pointAt(root, start)
    let (focus, focusOffset) = Browser.pointAt(root, start + text->String.length)
    act(() => {
      root->Browser.focus
      Browser.selectionIn(root)
      ->Nullable.getUnsafe
      ->Browser.place(anchor, anchorOffset, focus, focusOffset)
      dispatchOnDocument(event("selectionchange", {"bubbles": false}))
    })
  })
  on.step("the person cuts", () => {
    let cut = cancelableEvent("cut", {"bubbles": true, "cancelable": true})
    let copied = Dict.make()
    cut->defineCopied({
      "value": {
        getData: kind => copied->Dict.get(kind)->Option.getOr(""),
        setData: (kind, data) => copied->Dict.set(kind, data),
      },
    })
    act(() => editor()->dispatchEvent(cut))
  })
  on.step("the person leaves the editor", () => act(() => editor()->blur))
  on.step("the host focuses the editor at its end", () => focus(End))
  on.step("the host focuses the editor at its start", () => focus(Start))
  on.step("the host focuses the editor at offset {number}", (offset: int) => focus(At(offset)))
  on.step("the host gives the editor {string}", (markdown: string) =>
    act(() => root->ReactDOM.Client.Root.render(element(markdown)))
  )
  on.step("the host lets the person edit", () => {
    editable := true
    act(() => root->ReactDOM.Client.Root.render(element(shown.contents)))
  })

  on.step("the host receives {string}", (markdown: string) =>
    expect(received.contents->Array.at(-1)).toEqual(Some(markdown))
  )
  on.step("the host receives nothing", () => expect(received.contents).toEqual([]))
  on.step("the host receives the halves {string} and {string}", (before: string, after: string) =>
    expect(halves.contents).toEqual([{before, after}])
  )
  on.step("the host hears a backspace at the start", () => expect(backspaces.contents).toBe(1))
  on.step("the host hears no backspace at the start", () => expect(backspaces.contents).toBe(0))
  on.step("the host hears that the person left", () => expect(leaves.contents).toBe(1))
  on.step("the editor takes no caret", () =>
    expect(editor()->getAttribute("contenteditable")->Nullable.toOption).toEqual(Some("false"))
  )
  on.step("the editor takes a caret", () =>
    expect(editor()->getAttribute("contenteditable")->Nullable.toOption).toEqual(Some("true"))
  )
  on.step("the editor is the element it was", () => expect(editor() === first).toBe(true))
  on.step("the caret reads {string}", (text: string) => expect(caretIn(editor())).toEqual(Some(text)))
  // The editor's own attributes say how it edits, not how it looks: they
  // go, and what is left is the look the host would have to undo.
  on.step("the editor draws {string}", (html: string) => {
    let drawn = editor()->cloneNode
    ["contenteditable", "data-editor", "style"]->Array.forEach(name => drawn->removeAttribute(name))
    expect(drawn->outerHTML->String.replaceRegExp(/ id="[^"]*"/g, "")).toBe(html)
  })
}

given1("a block editor {string}", (on, written: string) => editor(on, written, ~tag=Span))
given1("a block editor {string} that the person may not edit", (on, written: string) =>
  editor(on, written, ~tag=Span, ~editable=false)
)
given2("a block editor {string} drawn as {string}", (on, written: string, tag: string) =>
  editor(on, written, ~tag=tagOf(tag))
)
