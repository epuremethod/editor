open EpureVitest
open Editor
open World

// Steps for Rule.feature. The section editor renders into jsdom from the
// port's rows, and the acts go through the DOM.

let blocksOf = (table): array<Section.block> =>
  toRecords(table)->Array.map((row: blockRow) => (row.block, row.text))

// What the browser does with a letter whose input the editor lets pass: it
// writes the letter where the DOM caret is.
let written: (Dom.element, string) => unit = %raw(`(root, text) => {
  const selection = root.ownerDocument.getSelection()
  const node = selection.focusNode
  const offset = selection.focusOffset
  if (node.nodeType === 3) {
    node.nodeValue = node.nodeValue.slice(0, offset) + text + node.nodeValue.slice(offset)
  } else {
    node.insertBefore(root.ownerDocument.createTextNode(text), node.childNodes[offset] ?? null)
  }
}`)

let editor = (on: given, table, ~editable) => {
  let section: Section.t = {id: "s", blocks: blocksOf(table), atoms: [], uses: []}
  let storage: Section.storage = {
    sections: [],
    update: _ => (),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }
  let state = View.prepare(section, ~rules=Dict.make())
  View.load(state, Storage.read(section))
  let container = render(on, <View state storage editable />)
  let root = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(root) => root
    | None => panic("No section editor is drawn")
    }
  let drawn = (id: string) =>
    switch container->querySelector(`#block-${id}`)->Nullable.toOption {
    | Some(element) => element
    | None => panic(`No block ${id} is drawn`)
    }
  let line = (element: Dom.element) =>
    element->getAttribute("class")->Nullable.getOr("")->String.split(" ")->Array.includes("rule")
  let pointed = (element: Dom.element, kind: string) =>
    act(() =>
      element->dispatchEvent(
        clickEvent(kind, {"bubbles": true, "cancelable": true, "detail": 1, "shiftKey": false}),
      )
    )
  let beforeInput = (inputType: string, ~data=?) => {
    let event = inputEvent(
      "beforeinput",
      {
        "inputType": inputType,
        "data": Nullable.fromOption(data),
        "bubbles": true,
        "cancelable": true,
      },
    )
    act(() => root()->dispatchEvent(event))
    event
  }

  on.step("the person clicks the block {string}", (id: string) => {
    let element = drawn(id)
    pointed(element, "mousedown")
    pointed(element, "mouseup")
    pointed(element, "click")
  })
  on.step("the person presses Backspace", () => ignore(beforeInput("deleteContentBackward")))
  on.step("the person presses the key {string}", (key: string) => {
    act(() =>
      root()->dispatchEvent(
        keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
      )
    )
    if !defaultPrevented(beforeInput("insertText", ~data=key)) {
      act(() => {
        written(root(), key)
        root()->dispatchEvent(event("input", {"bubbles": true}))
      })
    }
  })

  on.step("the block {string} draws a line", (id: string) => {
    let element = drawn(id)
    expect((line(element), element->textContent)).toEqual((true, ""))
  })
  on.step("the editor reads {string}", (text: string) => expect(root()->textContent).toBe(text))
  on.step("the block {string} is selected", (id: string) => {
    expect(drawn(id)->getAttribute("data-selected")->Nullable.toOption).toEqual(Some(""))
    expect(Edit.held(View.doc(state))).toEqual([id])
  })
  // A block drawn as a line shows as the row of a rule, before any text it
  // holds.
  on.step("the editor shows", table =>
    expect(
      root()
      ->querySelectorAll(`[id^="block-"]`)
      ->elements
      ->Array.map(block => (
        block->getAttribute("id")->Nullable.getOr("")->String.replace("block-", ""),
        (line(block) ? Form.rule : "") ++ Browser.plainText(block),
      )),
    ).toEqual(blocksOf(table))
  )
}

given1("a section editor", (on, table) => editor(on, table, ~editable=true))
given1("a section editor that the person may only read", (on, table) =>
  editor(on, table, ~editable=false)
)
