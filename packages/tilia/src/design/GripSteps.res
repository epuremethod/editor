open EpureVitest
open Editor
open World

// Steps for Grip.feature. The section editor renders into jsdom, and the
// mouse, the keys and the drag go through the DOM.

type lineRow = {line: string}

let blocksOf = (table): array<Section.block> =>
  toRecords(table)->Array.map((row: blockRow) => (row.block, row.text))

let linesOf = table => toRecords(table)->Array.map((row: lineRow) => row.line)->Array.join("\n")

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

// The DOM caret at the end of the last text of an element, where a click
// at the end of its line puts it. jsdom fires no selectionchange of its
// own.
let caretAtEnd: Dom.element => unit = %raw(`element => {
  const walker = element.ownerDocument.createTreeWalker(element, NodeFilter.SHOW_TEXT)
  let last = null
  while (walker.nextNode()) last = walker.currentNode
  const selection = element.ownerDocument.getSelection()
  if (last) selection.collapse(last, last.nodeValue.length)
  else selection.collapse(element, 0)
  element.ownerDocument.dispatchEvent(new Event("selectionchange"))
}`)

// jsdom lays nothing out. Each block takes a box 20 pixels high, one under
// the other, and the point under the pointer is the element the scenario
// names, until the scenario ends.
let laidOut: (Dom.element, (unit => unit) => unit) => unit = %raw(`(container, finished) => {
  const blocks = () => Array.from(container.querySelectorAll('[id^="block-"]'))
  const boxes = []
  for (const [index, block] of blocks().entries()) {
    const top = 100 + index * 20
    const box = {top, bottom: top + 20, left: 0, right: 600, width: 600, height: 20, x: 0, y: top}
    boxes.push([block, block.getBoundingClientRect])
    block.getBoundingClientRect = () => ({...box, toJSON: () => box})
  }
  finished(() => {
    for (const [block, measure] of boxes) block.getBoundingClientRect = measure
  })
}`)

let pointingAt: (Dom.element, (unit => unit) => unit) => unit = %raw(`(element, finished) => {
  const document = element.ownerDocument
  const had = Object.prototype.hasOwnProperty.call(document, "elementFromPoint")
  const before = document.elementFromPoint
  document.elementFromPoint = () => element
  finished(() => {
    if (had) document.elementFromPoint = before
    else delete document.elementFromPoint
  })
}`)

// A pointer event as the browser sends it. Over a captured pointer it goes
// to the grip, and otherwise to the element under the pointer; the move and
// the release go to the element under it, so the view listens on the
// document while a drag runs.
//
// A pointer event as the browser sends it for a mouse or a finger. jsdom
// may lack PointerEvent, so a mouse event then carries the pointer's
// fields.
let pointer: (Dom.element, string, string, float) => unit = %raw(`(element, kind, pointerType, y) => {
  const init = {bubbles: true, cancelable: true, pointerId: 1, pointerType, isPrimary: true,
    clientX: 300, clientY: y, button: 0, buttons: kind === "pointerup" ? 0 : 1}
  const event = typeof PointerEvent === "function"
    ? new PointerEvent(kind, init)
    : Object.assign(new MouseEvent(kind, init), {pointerId: 1, pointerType, isPrimary: true})
  element.dispatchEvent(event)
}`)

let body: unit => Dom.element = %raw(`() => document.body`)

// A move of the mouse at a height on the page.
let mouseAt: (Dom.element, float) => unit = %raw(`(element, y) => {
  element.dispatchEvent(new MouseEvent("mousemove", {bubbles: true, clientX: 10, clientY: y}))
}`)
@new
external commandKeyEvent: (
  string,
  {"key": string, "bubbles": bool, "cancelable": bool, "metaKey": bool, "ctrlKey": bool},
) => Dom.event = "KeyboardEvent"

let top: Dom.element => float = %raw(`element => element.getBoundingClientRect().top`)

let mouseOut: Dom.element => unit = %raw(`element => {
  const related = element.ownerDocument.body
  element.dispatchEvent(new MouseEvent("mouseout", {bubbles: true, relatedTarget: related}))
  related.dispatchEvent(new MouseEvent("mouseover", {bubbles: true, relatedTarget: element}))
}`)

let editor = (on: given, ~doc: Doc.t, ~editable) => {
  let finished = cleanup => on.test.onTestFinished(_ => cleanup())
  let storage: Section.storage = {
    sections: [],
    update: _ => (),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }
  let state = View.prepare(Storage.write(doc, ~id="s"))
  View.load(state, doc)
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
  let grip = (id: string) =>
    switch container->querySelector(`[data-grip="${id}"]`)->Nullable.toOption {
    | Some(element) => element
    | None => panic(`The block ${id} shows no grip`)
    }
  let gripped = () =>
    container
    ->querySelectorAll("[data-grip]")
    ->elements
    ->Array.map(element => element->getAttribute("data-grip")->Nullable.getOr(""))
  let mouse = (element: Dom.element, kind: string) =>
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
  let hover = (id: string) => mouse(drawn(id), "mousemove")
  let dragging: ref<option<(Dom.element, string, float)>> = ref(None)
  // Over the text, the element under the pointer is the block. In the
  // margin it is the page's body.
  let drag = (id: string, target: string, ~pointerType, ~margin=false) => {
    laidOut(container, finished)
    hover(id)
    let handle = grip(id)
    let over = margin ? body() : drawn(target)
    pointingAt(over, finished)
    act(() => pointer(handle, "pointerdown", pointerType, top(drawn(id)) +. 5.))
    act(() => pointer(over, "pointermove", pointerType, top(drawn(target)) +. 5.))
    dragging := Some((over, pointerType, top(drawn(target)) +. 5.))
  }
  let shows = table =>
    expect(
      root()
      ->querySelectorAll(`[id^="block-"]`)
      ->elements
      ->Array.map(block => (
        block->getAttribute("id")->Nullable.getOr("")->String.replace("block-", ""),
        Browser.plainText(block),
      )),
    ).toEqual(blocksOf(table))

  // A move at the height of a block: the margin and the grip are in no
  // block, so the view finds the block level with the mouse.
  let moveAt = (element: Dom.element, ~level: string) => {
    laidOut(container, finished)
    act(() => mouseAt(element, top(drawn(level)) +. 5.))
  }
  let gutter = () =>
    switch container->querySelector(".editor__gutter")->Nullable.toOption {
    | Some(element) => element
    | None => panic("No margin is drawn beside the text")
    }
  on.step("the person moves the mouse over the block {string}", hover)
  on.step("the person moves the mouse in the margin beside the block {string}", (id: string) =>
    moveAt(gutter(), ~level=id)
  )
  on.step("the person moves the mouse over the grip", () =>
    switch gripped() {
    | [id] => moveAt(grip(id), ~level=id)
    | _ => panic("No single block shows a grip")
    }
  )
  on.step("the person moves the mouse over the row {string}", hover)
  on.step("the mouse leaves the text", () => act(() => mouseOut(root())))
  on.step("the caret goes to the block {string}", (id: string) => act(() => caretAtEnd(drawn(id))))
  on.step("the person clicks in the block {string}", (id: string) => {
    let element = drawn(id)
    act(() => caretAtEnd(element))
    mouse(element, "mousedown")
    mouse(element, "mouseup")
    mouse(element, "click")
  })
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
  on.step("the person drags the grip of the block {string} over the top half of the block {string}", (
    id: string,
    target: string,
  ) => drag(id, target, ~pointerType="mouse"))
  on.step(
    "the person drags the grip of the block {string} up the margin to the top half of the block {string}",
    (id: string, target: string) => drag(id, target, ~pointerType="mouse", ~margin=true),
  )
  on.step(
    "the person drags the grip of the block {string} with a finger over the top half of the block {string}",
    (id: string, target: string) => drag(id, target, ~pointerType="touch"),
  )
  on.step("the person presses the grip of the block {string}", (id: string) => {
    laidOut(container, finished)
    hover(id)
    let handle = grip(id)
    let over = drawn(id)
    pointingAt(over, finished)
    let y = top(over) +. 5.
    act(() => pointer(handle, "pointerdown", "mouse", y))
    dragging := Some((over, "mouse", y))
  })
  on.step("the person presses Escape", () =>
    act(() =>
      root()->dispatchEvent(
        keyboardEvent("keydown", {"key": "Escape", "bubbles": true, "cancelable": true}),
      )
    )
  )
  on.step("the person lets go", () =>
    switch dragging.contents {
    | Some((over, pointerType, y)) => act(() => pointer(over, "pointerup", pointerType, y))
    | None => panic("The person lets go of no drag")
    }
  )

  let cellOf = (column: int, row: string) =>
    switch drawn(row)->querySelectorAll("td, th")->elements->Array.get(column - 1) {
    | Some(cell) => cell
    | None => panic(`Row ${row} draws no column ${Int.toString(column)}`)
    }
  let press = (handle: Dom.element, y) => {
    act(() => pointer(handle, "pointerdown", "mouse", y))
    act(() => pointer(handle, "pointerup", "mouse", y))
  }
  let clickGrip = (id: string) => {
    laidOut(container, finished)
    hover(id)
    let over = drawn(id)
    pointingAt(over, finished)
    press(grip(id), top(over) +. 5.)
  }
  let menu = () =>
    container->querySelectorAll("[data-menu] button")->elements->Array.map(button => button->textContent)
  on.step("the person clicks the grip of the row {string}", clickGrip)
  on.step("the person clicks the grip of the block {string}", clickGrip)
  on.step("the person moves the mouse over column {number} of row {string}", (
    column: int,
    row: string,
  ) => mouse(cellOf(column, row), "mousemove"))
  on.step("the person clicks in column {number} of row {string}", (column: int, row: string) => {
    let cell = cellOf(column, row)
    act(() => caretAtEnd(cell))
    mouse(cell, "mousedown")
    mouse(cell, "mouseup")
    mouse(cell, "click")
  })
  on.step("the person clicks the grip of column {number}", (column: int) =>
    switch container
    ->querySelector(`[data-column-grip="${Int.toString(column)}"]`)
    ->Nullable.toOption {
    | Some(handle) => press(handle, 0.)
    | None => panic(`Column ${Int.toString(column)} shows no grip`)
    }
  )
  on.step("the person chooses {string}", (choice: string) =>
    switch container
    ->querySelectorAll("[data-menu] button")
    ->elements
    ->Array.find(button => button->textContent == choice) {
    | Some(button) =>
      mouse(button, "mousedown")
      mouse(button, "mouseup")
      mouse(button, "click")
    | None => panic(`The menu holds no ${choice}`)
    }
  )
  on.step("the person clicks outside the editor", () => {
    act(() => pointer(body(), "pointerdown", "mouse", 0.))
    mouse(body(), "mousedown")
  })
  on.step("the person undoes", () =>
    act(() =>
      root()->dispatchEvent(
        commandKeyEvent(
          "keydown",
          {"key": "z", "bubbles": true, "cancelable": true, "metaKey": true, "ctrlKey": true},
        ),
      )
    )
  )

  on.step("the menu shows {string}", (choices: string) =>
    expect(menu()).toEqual(choices->String.split(", "))
  )
  on.step("no menu shows", () => expect(menu()).toEqual([]))
  on.step("only column {number} shows a grip", (column: int) =>
    expect(
      container
      ->querySelectorAll("[data-column-grip]")
      ->elements
      ->Array.map(handle => handle->getAttribute("data-column-grip")->Nullable.getOr("")),
    ).toEqual([Int.toString(column)])
  )
  on.step("the section reads", table =>
    expect(Notation.write(View.doc(state))).toBe(
      Notation.write(Notation.read(linesOf(table)).doc),
    )
  )

  on.step("only the block {string} shows a grip", (id: string) => expect(gripped()).toEqual([id]))
  on.step("only the row {string} shows a grip", (id: string) => expect(gripped()).toEqual([id]))
  on.step("no block shows a grip", () => expect(gripped()).toEqual([]))
  on.step("a line shows above the block {string}", (id: string) =>
    expect(
      container->querySelectorAll(`[data-above="${id}"]`)->elements->Array.length,
    ).toBe(1)
  )
  on.step("no line shows", () =>
    expect(
      container->querySelectorAll("[data-above], [data-below]")->elements->Array.length,
    ).toBe(0)
  )
  on.step("no block is hidden", () =>
    expect(root()->querySelectorAll("[hidden]")->elements->Array.length).toBe(0)
  )
  on.step("a ghost shows {string}", (text: string) =>
    expect(
      container->querySelectorAll("[data-ghost]")->elements->Array.map(ghost => ghost->textContent),
    ).toEqual([text])
  )
  on.step("the editor shows", shows)
}

let paragraphs = table => Storage.read({id: "s", blocks: blocksOf(table), atoms: [], uses: []})

given1("a section editor", (on, table) => editor(on, ~doc=paragraphs(table), ~editable=true))
given1("a section editor that the person may only read", (on, table) =>
  editor(on, ~doc=paragraphs(table), ~editable=false)
)
given1("a table in a section", (on, table) =>
  editor(on, ~doc=Notation.read(linesOf(table)).doc, ~editable=true)
)
