open EpureVitest
open Editor
open World

// Steps for Cells.feature. The view renders into jsdom, and the person's
// drag, key and paste go through the DOM.

type lineRow = {line: string}

@new
external altMouseEvent: (
  string,
  {"bubbles": bool, "cancelable": bool, "altKey": bool, "buttons": int},
) => Dom.event = "MouseEvent"

let linesOf = table => toRecords(table)->Array.map((row: lineRow) => row.line)->Array.join("\n")

given1("a table in a section", (on, table) => {
  let given = Notation.read(linesOf(table)).doc
  let storage: Section.storage = {
    sections: [],
    update: _ => (),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }
  let pressed: ref<option<Dom.event>> = ref(None)
  let editable = ref(true)

  let built: ref<option<(View.state, Dom.element)>> = ref(None)
  let ensure = () =>
    switch built.contents {
    | Some(done) => done
    | None =>
      let state = View.prepare(Storage.write(given, ~id="s"))
      View.load(state, given)
      let container = render(on, <View state storage editable=editable.contents />)
      built := Some((state, container))
      (state, container)
    }
  let editor = () => {
    let (_, container) = ensure()
    switch container->querySelector(".editor")->Nullable.toOption {
    | Some(root) => root
    | None => panic("No section editor is drawn")
    }
  }
  // The cell at a column counted from 1.
  let cellOf = (column: int, row: string) => {
    let (_, container) = ensure()
    switch container
    ->querySelectorAll(`#block-${row} > td, #block-${row} > th`)
    ->elements
    ->Array.get(column - 1) {
    | Some(cell) => cell
    | None => panic(`Row ${row} draws no column ${Int.toString(column)}`)
    }
  }
  let mouse = (cell: Dom.element, kind: string, ~buttons) => {
    let event = altMouseEvent(
      kind,
      {"bubbles": true, "cancelable": true, "altKey": true, "buttons": buttons},
    )
    act(() => cell->dispatchEvent(event))
    event
  }
  let press = (cell: Dom.element) => {
    pressed := Some(mouse(cell, "mousedown", ~buttons=1))
  }
  let beforeInput = (inputType: string, ~text=?) => {
    let event = inputEvent(
      "beforeinput",
      {"inputType": inputType, "data": Nullable.null, "bubbles": true, "cancelable": true},
    )
    text->Option.forEach(text => defineTransfer(event, {"value": {getData: _ => text}}))
    act(() => editor()->dispatchEvent(event))
  }

  on.step(
    "the person drags with Alt from column {number} of row {string} to column {number} of row {string}",
    (from: int, first: string, to: int, last: string) => {
      press(cellOf(from, first))
      let target = cellOf(to, last)
      ignore(mouse(target, "mousemove", ~buttons=1))
      ignore(mouse(target, "mouseup", ~buttons=0))
    },
  )
  on.step("the person presses with Alt in column {number} of row {string}", (
    column: int,
    row: string,
  ) => {
    let cell = cellOf(column, row)
    press(cell)
    ignore(mouse(cell, "mouseup", ~buttons=0))
  })
  on.step("the person may only read the section", () => editable := false)
  on.step("the person presses Backspace", () => beforeInput("deleteContentBackward"))
  on.step("the person pastes", table =>
    beforeInput(
      "insertFromPaste",
      ~text=toRecords(table)->Array.map((row: textRow) => row.text)->Array.join("\n"),
    )
  )

  on.step("the section reads", table => {
    let (state, _) = ensure()
    expect(Notation.write(View.doc(state), ~labels=true)).toBe(
      Notation.write(Notation.read(linesOf(table)).doc, ~labels=true),
    )
  })
  on.step("the mouse down was prevented", () =>
    expect(pressed.contents->Option.map(defaultPrevented)).toEqual(Some(true))
  )
  // Each cell drawn as selected, as its row and its column counted from 1.
  let drawnSelected = () => {
    let (_, container) = ensure()
    container
    ->querySelectorAll("td[data-selected], th[data-selected]")
    ->elements
    ->Array.map(cell => {
      let row = cell->Browser.parent->Nullable.getUnsafe
      let id = row->getAttribute("id")->Nullable.getOr("")->String.replace("block-", "")
      let column = row->Browser.children->Browser.listed->Array.indexOf(cell) + 1
      id ++ Int.toString(column)
    })
  }
  on.step("the cells drawn as selected are {string}", (written: string) =>
    expect(drawnSelected()).toEqual(written->String.split(", "))
  )
  on.step("no cell draws as selected", () => expect(drawnSelected()).toEqual([]))
  on.step("the cell in column {number} of row {string} keeps its spaces", (
    column: int,
    row: string,
  ) => expect(cellOf(column, row)->whiteSpace).toBe("pre-wrap"))
  on.step("the cell in column {number} of row {string} takes the host's white space", (
    column: int,
    row: string,
  ) => expect(cellOf(column, row)->whiteSpace).toBe(""))
})
