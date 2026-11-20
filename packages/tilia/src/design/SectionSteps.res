open EpureVitest
open Editor
open World

// Steps for Section.feature. The section renders into jsdom, with a prefix
// when the scenario gives one, and the acts go through the DOM.

type lineRow = {line: string}
type clipboard = {getData: string => string, setData: (string, string) => unit}
@val @scope("Object")
external defineCopied: (Dom.event, @as("clipboardData") _, {"value": clipboard}) => unit =
  "defineProperty"

let section = (on: given, table, ~prefix=?) => {
  let given = sectionOf(table)
  let storage: Section.storage = {
    sections: [],
    update: _ => (),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }
  let state = View.prepare(Storage.write(given, ~id="s"), ~rules=Dict.make())
  View.load(state, given)
  let container = render(on, <View state storage ?prefix />)
  let editor = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(editor) => editor
    | None => panic("No section editor is drawn")
    }
  let copied = Dict.make()

  // The DOM selection from one position between blocks to another, the
  // positions counted among the children of the table's parent.
  let selectAround = (~anchorAfter, ~focusAfter) => {
    let table = switch container->querySelector("table")->Nullable.toOption {
    | Some(table) => table
    | None => panic("No table is drawn")
    }
    let parent = table->Browser.parent->Nullable.getUnsafe
    let at = parent->Browser.children->Browser.listed->Array.indexOf(table)
    let root = editor()
    act(() => {
      root->Browser.focus
      Browser.selectionIn(root)
      ->Nullable.getUnsafe
      ->Browser.place(
        parent,
        anchorAfter ? at + 1 : at,
        parent,
        focusAfter ? at + 1 : at,
      )
      dispatchOnDocument(event("selectionchange", {"bubbles": false}))
    })
  }

  on.step("the person types {string}", (text: string) => typeInto(editor(), text))
  on.step("the person selects from before the table to after it", () =>
    selectAround(~anchorAfter=false, ~focusAfter=true)
  )
  on.step("the person selects from after the table to before it", () =>
    selectAround(~anchorAfter=true, ~focusAfter=false)
  )
  on.step("the person clicks right after the table", () => {
    selectAround(~anchorAfter=true, ~focusAfter=true)
    act(() => editor()->dispatchEvent(mouseEvent("mouseup", {"bubbles": true})))
  })
  on.step("the person presses Enter", () =>
    act(() =>
      editor()->dispatchEvent(
        inputEvent(
          "beforeinput",
          {
            "inputType": "insertParagraph",
            "data": Nullable.null,
            "bubbles": true,
            "cancelable": true,
          },
        ),
      )
    )
  )
  on.step("the person clicks in block {string}", (id: string) => {
    let root = editor()
    let block = root->Browser.query(`#block-${id}`)->Nullable.getUnsafe
    act(() => {
      root->Browser.focus
      let (node, offset) = Browser.pointAt(block, 0)
      Browser.selectionIn(root)->Nullable.getUnsafe->Browser.place(node, offset, node, offset)
      dispatchOnDocument(event("selectionchange", {"bubbles": false}))
    })
  })
  on.step("the person presses Backspace", () =>
    act(() =>
      editor()->dispatchEvent(
        inputEvent(
          "beforeinput",
          {
            "inputType": "deleteContentBackward",
            "data": Nullable.null,
            "bubbles": true,
            "cancelable": true,
          },
        ),
      )
    )
  )
  on.step("the DOM caret is at the end of block {string}", (id: string) => {
    let root = editor()
    let block = root->Browser.query(`#block-${id}`)->Nullable.getUnsafe
    let selection = Browser.selectionIn(root)->Nullable.getUnsafe
    let (node, offset) = (
      selection->Browser.anchorNode->Nullable.getUnsafe,
      selection->Browser.anchorOffset,
    )
    expect(block->Browser.contains(node)).toBe(true)
    expect(Browser.offsetOf(block, node, offset)).toBe(Browser.plainText(block)->String.length)
  })
  on.step("the DOM caret is after the box of block {string}", (id: string) => {
    let root = editor()
    let box = root->Browser.query(`#block-${id} .task__box`)->Nullable.getUnsafe
    let selection = Browser.selectionIn(root)->Nullable.getUnsafe
    let (node, offset) = (
      selection->Browser.anchorNode->Nullable.getUnsafe,
      selection->Browser.anchorOffset,
    )
    let after = switch node->Browser.children->Browser.listed->Array.indexOf(box) {
    | -1 => Int.bitwiseAnd(box->Browser.position(node), 4) != 0
    | index => offset > index
    }
    expect(after).toBe(true)
  })
  on.step("the person copies", () => {
    let copy = event("copy", {"bubbles": true})
    copy->defineCopied({
      "value": {
        getData: kind => copied->Dict.get(kind)->Option.getOr(""),
        setData: (kind, data) => copied->Dict.set(kind, data),
      },
    })
    act(() => editor()->dispatchEvent(copy))
  })
  on.step("block {string} holds {string}", (id: string, text: string) =>
    expect(Doc.block(View.doc(state), id)->Option.map(block => block.content.text)).toEqual(
      Some(text),
    )
  )
  on.step("the copy reads", table =>
    expect(copied->Dict.get("text/plain")).toEqual(
      Some(toRecords(table)->Array.map((row: lineRow) => row.line)->Array.join("\n")),
    )
  )
  let caret = () =>
    View.doc(state).selection->Option.map(selection => (selection.anchor, selection.focus))
  on.step("the caret is at the end of block {string}", (id: string) => {
    let length = Doc.block(View.doc(state), id)->Option.mapOr(0, block => block.content.text->String.length)
    let point = {Doc.block: id, offset: length}
    expect(caret()).toEqual(Some((point, point)))
  })
  on.step("an empty row follows block {string} with the caret in its first cell", (id: string) => {
    let doc = View.doc(state)
    let next = doc.blocks->Array.get(Doc.find(doc, id)->Option.getOr(-2) + 1)
    expect(next->Option.map(block => (block.form, block.content.text))).toEqual(Some((Row, "\n")))
    let point = {Doc.block: next->Option.mapOr("", block => block.id), offset: 0}
    expect(caret()).toEqual(Some((point, point)))
  })
  on.step("the selection runs from the end of block {string} to the start of block {string}", (
    last: string,
    first: string,
  ) => {
    let doc = View.doc(state)
    let length = Doc.block(doc, last)->Option.mapOr(0, block => block.content.text->String.length)
    expect(doc.selection->Option.map(selection => (selection.anchor, selection.focus))).toEqual(
      Some(({Doc.block: last, offset: length}, {Doc.block: first, offset: 0})),
    )
  })
}

given2("a section editor with the prefix {string}", (on, prefix: string, table) =>
  section(on, table, ~prefix)
)
given1("a section editor", (on, table) => section(on, table))
