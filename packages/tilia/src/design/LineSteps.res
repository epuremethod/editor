open EpureVitest
open Editor
open World

// Steps for Line.feature. The line renders into jsdom with a host that
// keeps what it hears, and the acts go through the DOM.

given1("a line {string}", (on, written: string) => {
  let received: ref<array<string>> = ref([])
  let halves: ref<array<Line.halves>> = ref([])
  let backspaces = ref(0)
  let leaves = ref(0)
  let handle: React.ref<Nullable.t<Line.handle>> = React.createRef()

  let element = markdown =>
    <Line
      markdown
      onChange={markdown => received := received.contents->Array.concat([markdown])}
      onEnter={cut => halves := halves.contents->Array.concat([cut])}
      onBackspaceAtStart={() => backspaces := backspaces.contents + 1}
      onLeave={() => leaves := leaves.contents + 1}
      ref={Some(handle)}
    />

  let container = createElement("div")
  appendToBody(container)
  let root = ReactDOM.Client.createRoot(container)
  act(() => root->ReactDOM.Client.Root.render(element(written->String.replace(caret, ""))))
  on.test.onTestFinished(_ => act(() => root->ReactDOM.Client.Root.unmount()))

  let line = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(line) => line
    | None => panic("No line is drawn")
    }
  let focus = (at: Line.at) =>
    switch handle.current->Nullable.toOption {
    | Some({focus}) => act(() => focus(at))
    | None => panic("The line gives no handle")
    }

  switch written->String.indexOf(caret) {
  | -1 => ()
  | _ =>
    let {doc} = Notation.read(written->String.replace(caret, "|"), ~line=true)
    switch doc.selection {
    | Some({focus: {offset}}) => focus(At(offset))
    | None => panic(`The line ${written} holds no caret`)
    }
  }

  let key = (key: string) =>
    act(() =>
      line()->dispatchEvent(
        keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
      )
    )
  let input = (inputType: string) =>
    act(() =>
      line()->dispatchEvent(
        inputEvent(
          "beforeinput",
          {"inputType": inputType, "data": Nullable.null, "bubbles": true, "cancelable": true},
        ),
      )
    )

  on.step("the person types {string}", (text: string) => typeInto(line(), text))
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
  on.step("the person leaves the line", () => act(() => line()->blur))
  on.step("the host focuses the line at its end", () => focus(End))
  on.step("the host focuses the line at its start", () => focus(Start))
  on.step("the host focuses the line at offset {number}", (offset: int) => focus(At(offset)))
  on.step("the host gives the line {string}", (markdown: string) =>
    act(() => root->ReactDOM.Client.Root.render(element(markdown)))
  )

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
  on.step("the caret reads {string}", (text: string) => expect(caretIn(line())).toEqual(Some(text)))
  // The line's own attributes say how it edits, not how it looks: they go,
  // and what is left is the look the host would have to undo.
  on.step("the line draws {string}", (html: string) => {
    let drawn = line()->cloneNode
    ["contenteditable", "data-editor", "style"]->Array.forEach(name => drawn->removeAttribute(name))
    expect(drawn->outerHTML->String.replaceRegExp(/ id="[^"]*"/g, "")).toBe(html)
  })
})
