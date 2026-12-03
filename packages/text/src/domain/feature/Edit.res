// The edits, each a pure function on the document. No function here touches
// the DOM.

let kindOf = (name: string): Doc.kind =>
  switch name {
  | "bold" => Bold
  | "italic" => Italic
  | "code" => Code
  | other => panic(`The mark ${other} is not known`)
  }

let indexOf = (doc: Doc.t, id) =>
  switch Doc.find(doc, id) {
  | Some(index) => index
  | None => panic(`The block ${id} is not in the document`)
  }

let blockAt = (doc: Doc.t, index) => doc.blocks->Array.getUnsafe(index)

let caret = (block: Doc.id, offset, pending): option<Doc.selection> => Some({
  anchor: {block, offset},
  focus: {block, offset},
  pending,
})

// A display holds one reference alone. A block that no longer does, after
// any edit, is prose again. A block marked in a callout with no start above
// it is an ordinary block again. Each numbered item under the first of its
// list takes the next number.
let settle = (doc: Doc.t): Doc.t => {
  let open_ = ref(false)
  {
    ...doc,
    blocks: doc.blocks
    ->Array.map(block => {
      let block =
        block.form == Display && !Runs.soleRef(block.content) ? {...block, form: Paragraph} : block
      if Doc.isStart(block) {
        open_ := true
        block
      } else if Doc.isIn(block) {
        open_.contents ? block : {...block, inCallout: ?None}
      } else {
        open_ := false
        block
      }
    })
    ->Numbering.renumber,
  }
}

// The content of the block at `index`. Its form stays, and nothing settles.
let replace = (doc: Doc.t, index, content: Doc.text): Doc.t => {
  ...doc,
  blocks: doc.blocks->Array.with(index, {...blockAt(doc, index), content}),
}

// The blocks from `from` to `to`, `to` excluded, give way to `blocks`.
let splice = (doc: Doc.t, ~from, ~to, blocks: array<Doc.block>): Doc.t =>
  settle({
    ...doc,
    blocks: doc.blocks->Array.toSpliced(~start=from, ~remove=to - from, ~insert=blocks),
  })

// The block at `index`, changed by `change`.
let update = (doc: Doc.t, index, change: Doc.block => Doc.block): Doc.t =>
  settle({...doc, blocks: doc.blocks->Array.with(index, change(blockAt(doc, index)))})

let blockOf = (doc: Doc.t, id) => blockAt(doc, indexOf(doc, id))

// The answers of a block's form when its text parts into fields.
let fieldsOf = (block: Doc.block) => Behavior.fields(block.form)

let placeOf = (block: Doc.block) => fieldsOf(block)->Option.mapOr(Behavior.Alone, f => f.place)
let heads = (block: Doc.block) => placeOf(block) == Heads
let continues = (block: Doc.block) => placeOf(block) == Continues

// Whether the block holding a point holds plain text: no mark and no
// reference.
let plainHolds = (doc: Doc.t, point: Doc.point) => !Behavior.marks(blockOf(doc, point.block).form)
let startHolds = (doc: Doc.t, point: Doc.point) => Doc.isStart(blockOf(doc, point.block))
let codeHolds = (doc: Doc.t, point: Doc.point) => Doc.isCode(blockOf(doc, point.block))
let tableHolds = (doc: Doc.t, point: Doc.point) => Doc.isTable(blockOf(doc, point.block))

// Whether the block at `index` is a start, is in a callout, or is in a table.
let startAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isStart)
let inAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isIn)
let tableAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isTable)

// The line of a text around `offset`: where it starts and where it ends.
let lineAround = (text: string, offset) => {
  let start = text->String.slice(~start=0, ~end=offset)->String.lastIndexOf("\n") + 1
  let stop = switch text->String.indexOfFrom("\n", offset) {
  | -1 => text->String.length
  | at => at
  }
  (start, stop)
}

let plain = (text: string): Doc.text => {text, marks: []}

let none = plain("")

// The start of the callout the block at `index` sits in, or is.
let rec startOf = (doc: Doc.t, index) =>
  switch doc.blocks->Array.get(index) {
  | Some(block) if Doc.isStart(block) => Some(index)
  | Some(block) if Doc.isIn(block) => startOf(doc, index - 1)
  | _ => None
  }

let caretOn = (doc: Doc.t, block: Doc.id, offset) => {
  ...doc,
  selection: caret(block, offset, []),
}

// The caret at an offset of a block, taking the marks of its place.
let caretAt = (doc: Doc.t, block: Doc.id, offset) => {
  ...doc,
  selection: caret(block, offset, Runs.placed(blockOf(doc, block).content, offset)),
}

let cellEnd = (doc: Doc.t, block: Doc.id, column) =>
  caretAt(doc, block, Table.nth(blockOf(doc, block).content.text, column).stop)

let cellStart = (doc: Doc.t, block: Doc.id, column) =>
  caretAt(doc, block, Table.nth(blockOf(doc, block).content.text, column).start)

// The header of the table the block at `index` is in.
let rec headerOf = (doc: Doc.t, index) =>
  index == 0 || Doc.isHeader(blockAt(doc, index)) ? index : headerOf(doc, index - 1)

// The last block of the run that `test` keeps after the block at `index`,
// or `index` when the next block fails it.
let rec lastOf = (doc: Doc.t, index, test) =>
  doc.blocks->Array.get(index + 1)->Option.mapOr(false, test) ? lastOf(doc, index + 1, test) : index

// The last row of the table whose header is at `header`.
let lastRowOf = (doc: Doc.t, header) => lastOf(doc, header, Doc.isRow)

let dropped = (doc: Doc.t, index) => splice(doc, ~from=index, ~to=index + 1, [])

// Changes the header and every row of a table.
let overTable = (doc: Doc.t, header, change: Doc.block => Doc.block) => {
  let last = lastRowOf(doc, header)
  {
    ...doc,
    blocks: doc.blocks->Array.mapWithIndex((block, index) =>
      index < header || index > last ? block : change(block)
    ),
  }
}

let addColumn = (doc: Doc.t, header, ~at) =>
  overTable(doc, header, block => {
    let content = Table.insertCell(block.content, ~at)
    switch block.form {
    | Table({aligns}) => {
        ...block,
        content,
        form: Table({aligns: aligns->Array.toSpliced(~start=at, ~remove=0, ~insert=[Doc.Natural])}),
      }
    | _ => {...block, content}
    }
  })

let removeColumn = (doc: Doc.t, header, ~at) =>
  overTable(doc, header, block => {
    let content = Table.deleteCell(block.content, ~at)
    switch block.form {
    | Table({aligns}) => {
        ...block,
        content,
        form: Table({aligns: aligns->Array.toSpliced(~start=at, ~remove=1, ~insert=[])}),
      }
    | _ => {...block, content}
    }
  })

// The table as one empty paragraph, which keeps the header's id.
let tableGone = (doc: Doc.t, header) => {
  let first = blockAt(doc, header)
  let paragraph = {...first, form: Paragraph, content: plain("")}
  {
    ...splice(doc, ~from=header, ~to=lastRowOf(doc, header) + 1, [paragraph]),
    selection: caret(first.id, 0, []),
  }
}

let newRow = (doc: Doc.t, header, ~id: Doc.id): Doc.block => {
  let first = blockAt(doc, header)
  {
    id,
    form: Row,
    content: Table.empty(Table.count(first.content.text)),
    inCallout: ?first.inCallout,
  }
}

let rowAfter = (doc: Doc.t, index, row: Doc.block) =>
  splice(doc, ~from=index + 1, ~to=index + 1, [row])

// An empty row under the row at `index`, under `id`, with the caret in its
// cell of `column`.
let rowUnder = (doc: Doc.t, index, ~id: Doc.id, ~column) =>
  cellStart(rowAfter(doc, index, newRow(doc, headerOf(doc, index), ~id)), id, column)

// An empty cell shrinks the table, as `Behavior.Shrinks` says.
let emptied = (doc: Doc.t, index, ~column) => {
  let here = blockAt(doc, index)
  let header = headerOf(doc, index)
  let last = lastRowOf(doc, header)
  let isBlank = (block: Doc.block) => {
    let {start, stop} = Table.nth(block.content.text, column)
    start == stop
  }
  if doc.blocks->Array.slice(~start=header, ~end=last + 1)->Array.every(isBlank) {
    if Table.count(here.content.text) == 1 {
      Some(tableGone(doc, header))
    } else {
      let doc = removeColumn(doc, header, ~at=column)
      Some(column > 0 ? cellEnd(doc, here.id, column - 1) : cellStart(doc, here.id, 0))
    }
  } else if Doc.isRow(here) && Table.isEmpty(here.content) {
    let above = blockAt(doc, index - 1)
    Some(cellEnd(dropped(doc, index), above.id, Table.count(above.content.text) - 1))
  } else {
    None
  }
}

let shrinks = (doc: Doc.t, index, fields: Behavior.fields, field: Fields.field) =>
  fields.empty == Shrinks && field.start == field.stop
    ? emptied(doc, index, ~column=field.index)
    : None

// Backspace at the start of a field: nothing joins. An empty field does what
// its form says. Otherwise the caret goes to the end of the field before, or
// of the block a row goes on from.
let backField = (doc: Doc.t, index, fields: Behavior.fields, field: Fields.field) => {
  let here = blockAt(doc, index)
  switch shrinks(doc, index, fields, field) {
  | Some(doc) => doc
  | None if field.index > 0 => caretAt(doc, here.id, field.start - 1)
  | None if fields.empty == Unforms && Fields.isEmpty(here.content.text, fields.parting) => {
      ...update(doc, index, here => {...here, form: Paragraph, content: none}),
      selection: caret(here.id, 0, []),
    }
  | None if fields.place == Continues =>
    let above = blockAt(doc, index - 1)
    caretAt(doc, above.id, above.content.text->String.length)
  | None => doc
  }
}

// Delete at the end of a field: nothing joins. An empty field does what its
// form says. Where the form goes on, the caret goes to the start of the next
// field, or of the row that goes on from this block.
let forwardField = (doc: Doc.t, index, fields: Behavior.fields, field: Fields.field) => {
  let here = blockAt(doc, index)
  switch shrinks(doc, index, fields, field) {
  | Some(doc) => doc
  | None if !fields.onward => doc
  | None if !Fields.isLast(here.content.text, field) => caretAt(doc, here.id, field.stop + 1)
  | None =>
    switch doc.blocks->Array.get(index + 1) {
    | Some(next) if continues(next) => caretAt(doc, next.id, 0)
    | _ => doc
    }
  }
}

// Selects one reference whole, the way a backspace beside an atom does.
let selectMark = (doc: Doc.t, block: Doc.id, mark: Doc.mark): Doc.t => {
  ...doc,
  selection: Some({
    anchor: {block, offset: mark.start},
    focus: {block, offset: mark.stop},
    pending: [],
  }),
}

// The two ends of a selection in document order.
let ordered = (doc: Doc.t, selection: Doc.selection) => {
  let {anchor, focus} = selection
  let a = indexOf(doc, anchor.block)
  let f = indexOf(doc, focus.block)
  a < f || (a == f && anchor.offset <= focus.offset) ? (anchor, focus) : (focus, anchor)
}

// A selection of cells is never a caret, even when it holds one cell.
let collapsed = (selection: Doc.selection) =>
  selection.anchor == selection.focus && selection.cells != Some(true)

// The first and last block a selection covers, by index.
let reach = (doc: Doc.t, selection: Doc.selection) => {
  let (start, stop) = ordered(doc, selection)
  (indexOf(doc, start.block), indexOf(doc, stop.block))
}

// The cells a selection of cells holds: the rows from `top` to `bottom`, by
// index, and in each row the columns from `left` to `right`, all included.
type cells = {top: int, bottom: int, left: int, right: int}

// The cells a selection holds, when it is a selection of cells with both
// ends in one table.
let cellsOf = (doc: Doc.t, selection: Doc.selection): option<cells> => {
  let {anchor, focus} = selection
  let a = indexOf(doc, anchor.block)
  let f = indexOf(doc, focus.block)
  let column = (point: Doc.point) =>
    Table.at(blockOf(doc, point.block).content.text, point.offset).index
  selection.cells == Some(true) &&
  tableAt(doc, a) &&
  tableAt(doc, f) &&
  headerOf(doc, a) == headerOf(doc, f)
    ? Some({
        top: Math.Int.min(a, f),
        bottom: Math.Int.max(a, f),
        left: Math.Int.min(column(anchor), column(focus)),
        right: Math.Int.max(column(anchor), column(focus)),
      })
    : None
}

// The cells the document's selection holds.
let selectedCells = (doc: Doc.t) =>
  doc.selection->Option.flatMap(selection => cellsOf(doc, selection))

// The cells from column `left` of each row from `top` on take the cells of
// `grid`, one row of the grid for each row of the table.
let fillRows = (doc: Doc.t, ~top, ~left, grid: array<array<Doc.text>>) =>
  grid->Array.reduceWithIndex(doc, (doc, cells, at) =>
    update(doc, top + at, block => {...block, content: Table.fill(block.content, ~at=left, cells)})
  )

// Selected cells lose their text and keep the grid. The caret goes to the
// start of the first of them.
let clearCells = (doc: Doc.t, {top, bottom, left, right}: cells) => {
  let blank = Array.make(~length=right - left + 1, none)
  let doc = fillRows(doc, ~top, ~left, Array.make(~length=bottom - top + 1, blank))
  cellStart(doc, blockAt(doc, top).id, left)
}

// Moves an end of a range that lands in a whole block to that block's far
// edge, away from the other end. A caret stays where it is.
let holdWhole = (doc: Doc.t, selection: Doc.selection): Doc.selection =>
  if collapsed(selection) {
    selection
  } else {
    let (start, _) = ordered(doc, selection)
    let edge = (point: Doc.point) => {
      let block = blockOf(doc, point.block)
      Behavior.whole(block.form)
        ? {...point, offset: point == start ? 0 : block.content.text->String.length}
        : point
    }
    {...selection, anchor: edge(selection.anchor), focus: edge(selection.focus)}
  }

// A whole block with no text, a rule: a caret in it holds it.
let bare = (block: Doc.block) => Behavior.whole(block.form) && block.content.text == ""

// The ids of the whole blocks the selection covers from edge to edge, or
// the bare block that holds the caret.
let held = (doc: Doc.t): array<Doc.id> =>
  switch doc.selection {
  | Some({focus} as selection) if collapsed(selection) =>
    let block = blockOf(doc, focus.block)
    bare(block) ? [block.id] : []
  | Some(selection) =>
    let (start, stop) = ordered(doc, selection)
    let (from, to) = reach(doc, selection)
    doc.blocks
    ->Array.slice(~start=from, ~end=to + 1)
    ->Array.filter(block =>
      Behavior.whole(block.form) &&
      (block.id != start.block || start.offset == 0) &&
      (block.id != stop.block || stop.offset == block.content.text->String.length)
    )
    ->Array.map(block => block.id)
  | None => []
  }

// The whole block the selection holds alone, when it covers nothing else.
let heldAlone = (doc: Doc.t): option<Doc.id> =>
  switch (doc.selection, held(doc)) {
  | (Some({anchor, focus}), [id]) if anchor.block == id && focus.block == id => Some(id)
  | _ => None
  }

// The text of a block without the span between two offsets. The newlines
// between its fields stay.
let cleared = (block: Doc.block, ~from, ~to) =>
  switch fieldsOf(block) {
  | Some({parting}) => Fields.clear(block.content, parting, ~from, ~to)
  | None => Runs.splice(block.content, ~from, ~to, ~inserted=none)
  }

// What the last block of a range keeps after it: its text, or for a block
// with fields, what its last field holds after the range, as plain text.
let rest = (block: Doc.block, ~stop) => {
  let text = block.content.text
  switch fieldsOf(block) {
  | Some({parting}) =>
    let last = Fields.at(text, parting, text->String.length)
    plain(text->String.slice(~start=Math.Int.max(stop, last.start)))
  | None => Runs.slice(block.content, ~from=stop, ~to=text->String.length)
  }
}

// A range with an end in a table keeps the grid: each row in it loses the
// text and keeps its cells, a block at the other end is trimmed, or kept
// whole when it has fields, the blocks between go, and nothing joins.
let clearRange = (doc: Doc.t, ~start: Doc.point, ~stop: Doc.point, ~from, ~to) => {
  let kept = (block: Doc.block, index) => {
    let lo = index == from ? start.offset : 0
    let hi = index == to ? stop.offset : block.content.text->String.length
    let end = index == from || index == to
    let trimmed = () => Some({...block, content: cleared(block, ~from=lo, ~to=hi)})
    switch fieldsOf(block) {
    | _ if index < from || index > to => Some(block)
    | Some({range: Grid}) => trimmed()
    | None if end => trimmed()
    | Some(_) if end => Some(block)
    | _ => None
    }
  }
  let blocks = doc.blocks->Array.mapWithIndex(kept)->Array.keepSome
  settle({...doc, blocks, selection: caret(start.block, start.offset, [])})
}

// Whether the selection holds cells, or runs over a newline of a row: the
// browser cannot type over it, since the cells are apart.
let crossesCells = (doc: Doc.t) =>
  selectedCells(doc) != None ||
    switch doc.selection {
    | Some(selection) =>
      !collapsed(selection) &&
      (selection.anchor.block != selection.focus.block ||
        (Doc.isTable(blockOf(doc, selection.focus.block)) && {
          let text = blockOf(doc, selection.focus.block).content.text
          Table.at(text, selection.anchor.offset).index !=
            Table.at(text, selection.focus.offset).index
        })) &&
      (tableHolds(doc, selection.anchor) || tableHolds(doc, selection.focus))
    | None => false
    }

// A range across blocks with no end in a table. The first block keeps its
// text before the range and the last its text after it, the blocks between
// go, and the two ends join, as the forms at the ends say. A block that holds
// no mark takes the text that joins it as plain text.
let across = (doc: Doc.t, ~start: Doc.point, ~stop: Doc.point, ~from, ~to) => {
  let head = blockAt(doc, from)
  let last = blockAt(doc, to)
  let length = (block: Doc.block) => block.content.text->String.length
  switch (fieldsOf(head), fieldsOf(last)) {
  | (None, Some({range: Plain, parting})) | (Some({range: Whole}), Some({range: Plain, parting})) =>
    // Nothing joins. The last block keeps its first field and what follows
    // the range. The first keeps its text before the range, or all of it
    // when it has fields.
    let trimmed = fieldsOf(head) == None
    let first = trimmed ? Runs.slice(head.content, ~from=0, ~to=start.offset) : head.content
    let lead = Fields.nth(last.content.text, parting, 0)
    let kept =
      last.content.text->String.slice(~start=0, ~end=lead.stop) ++
      Fields.separator ++
      rest(last, ~stop=stop.offset).text
    let blocks = [{...head, content: first}, {...last, content: plain(kept)}]
    {
      ...splice(doc, ~from, ~to=to + 1, blocks),
      selection: trimmed
        ? caret(start.block, start.offset, Runs.before(first, start.offset))
        : caret(head.id, length(head), []),
    }
  | (Some({range: Whole}), _) =>
    let content = Runs.slice(last.content, ~from=stop.offset, ~to=length(last))
    {
      ...splice(doc, ~from, ~to=to + 1, [{...last, content}]),
      selection: caret(last.id, 0, Runs.before(content, 0)),
    }
  | (_, ends) =>
    let tail = switch ends {
    | Some({range: Whole}) => none
    | _ => rest(last, ~stop=stop.offset)
    }
    let kept = cleared(head, ~from=start.offset, ~to=length(head))
    let content = Behavior.marks(head.form)
      ? Runs.concat(kept, tail)
      : plain(kept.text ++ tail.text)
    {
      ...splice(doc, ~from, ~to=to + 1, [{...head, content}]),
      selection: caret(start.block, start.offset, Runs.before(content, start.offset)),
    }
  }
}

// Removes the text a selection over a range holds. In one block its text
// goes, and the newlines between its fields stay. Across blocks the ends
// join as their forms say, and a range with an end in a table keeps the
// grid.
let deleteText = (doc: Doc.t, selection: Doc.selection): Doc.t => {
  let (start, stop) = ordered(doc, selection)
  let from = indexOf(doc, start.block)
  let to = indexOf(doc, stop.block)
  let grid = index => fieldsOf(blockAt(doc, index))->Option.mapOr(false, f => f.range == Grid)
  if grid(from) || grid(to) {
    clearRange(doc, ~start, ~stop, ~from, ~to)
  } else if from == to {
    let content = cleared(blockAt(doc, from), ~from=start.offset, ~to=stop.offset)
    settle({
      ...replace(doc, from, content),
      selection: caret(start.block, start.offset, Runs.before(content, start.offset)),
    })
  } else {
    across(doc, ~start, ~stop, ~from, ~to)
  }
}

// Removes what a selection over a range holds: the text of selected cells,
// or else the text between its two ends.
let deleteRange = (doc: Doc.t, selection: Doc.selection): Doc.t =>
  switch cellsOf(doc, selection) {
  | Some(cells) => clearCells(doc, cells)
  | None => deleteText(doc, selection)
  }

// Backspace or Delete over cells that cover every column of their rows
// removes those rows. The header stays: its cells are cleared. The caret
// goes to the first cell of the row under them, or else of the row above.
// Other cells are cleared.
let deleteCells = (doc: Doc.t, {top, bottom, left, right} as cells: cells) => {
  let header = headerOf(doc, top)
  let first = top == header ? top + 1 : top
  if left > 0 || right < Table.count(blockAt(doc, top).content.text) - 1 || first > bottom {
    clearCells(doc, cells)
  } else {
    let doc = top == header ? clearCells(doc, {...cells, bottom: header}) : doc
    let doc = splice(doc, ~from=first, ~to=bottom + 1, [])
    let under = doc.blocks->Array.get(first)->Option.filter(Doc.isRow)
    let row = under->Option.getOr(blockAt(doc, first - 1))
    cellStart(doc, row.id, 0)
  }
}

// Removes what a selection over a range holds, as Backspace and Delete do:
// whole rows of selected cells, or else what `deleteRange` removes.
let deleteSelected = (doc: Doc.t, selection: Doc.selection): Doc.t =>
  switch cellsOf(doc, selection) {
  | Some(cells) => deleteCells(doc, cells)
  | None => deleteText(doc, selection)
  }

type side = First | Second

// Two texts put end to end. A space parts them when both hold text and
// neither brings its own; the space takes the marks the two ends share.
let seamed = (a: Doc.text, b: Doc.text) => {
  let spaced =
    a.text != "" &&
    b.text != "" &&
    !Runs.blank(a.text, a.text->String.length - 1) &&
    !Runs.blank(b.text, 0)
  let seam = spaced
    ? {
        Doc.text: " ",
        marks: Runs.over(
          Runs.at(a, a.text->String.length - 1)->Array.filter(kind =>
            Runs.has(Runs.at(b, 0), kind)
          ),
          ~start=0,
          ~stop=1,
        ),
      }
    : {text: "", marks: []}
  (Runs.concat(Runs.concat(a, seam), b), seam.text->String.length)
}

// Joins a block with the one before it. The caret lands at the seam, on the
// side the caller says: the end of the first text or the start of the
// second.
let join = (doc: Doc.t, index, ~side): Doc.t => {
  let previous = blockAt(doc, index - 1)
  let current = blockAt(doc, index)
  let a = previous.content
  let (content, gap) = seamed(a, current.content)
  let offset = switch side {
  | First => a.text->String.length
  | Second => a.text->String.length + gap
  }
  {
    ...splice(doc, ~from=index - 1, ~to=index + 1, [{...previous, content}]),
    selection: caret(previous.id, offset, Runs.before(content, offset)),
  }
}

// Whether a backspace gives back the text typed before a shortcut: nothing
// has changed since the shortcut made the document.
let undoes = (doc: Doc.t) =>
  switch doc.shortcut {
  | Some({made}) =>
    made.blocks == doc.blocks && made.atoms == doc.atoms && made.selection == doc.selection
  | None => false
  }

// Backspace at the start of a block of prose. Right after a callout's start
// it goes back into the start, and the only block of a callout, empty,
// takes the callout with it and stays as an empty paragraph. A form turns
// back into prose before the block joins, and a display joins at once.
// Under a rule it selects the rule. A paragraph joins no block with fields:
// the caret goes to its end, and an empty paragraph goes. Otherwise the
// block joins the one before.
let backStart = (doc: Doc.t, index, prose: Behavior.prose) => {
  let here = blockAt(doc, index)
  let afterStart = startAt(doc, index - 1)
  switch doc.blocks->Array.get(index - 1) {
  | Some(_) if afterStart && Doc.isIn(here) && here.content.text == "" && !inAt(doc, index + 1) =>
    let paragraph = {...here, form: Paragraph, inCallout: ?None}
    {...splice(doc, ~from=index - 1, ~to=index + 1, [paragraph]), selection: caret(here.id, 0, [])}
  | _ if prose.unforms => update(doc, index, here => {...here, form: Paragraph})
  | Some(start) if afterStart => caretOn(doc, start.id, start.content.text->String.length)
  | Some(previous) if bare(previous) => caretOn(doc, previous.id, 0)
  | Some(previous) if here.form == Paragraph && fieldsOf(previous) != None =>
    let doc = caretOn(doc, previous.id, previous.content.text->String.length)
    here.content.text == "" ? splice(doc, ~from=index, ~to=index + 1, []) : doc
  | Some(_) => join(doc, index, ~side=Second)
  | None => doc
  }
}

// Backspace inside a block. After an atom it selects the atom, so nothing
// invisible is ever removed. Elsewhere it removes the character before the
// caret.
let backChar = (doc: Doc.t, index, offset) => {
  let here = blockAt(doc, index)
  switch Runs.refEnding(here.content, offset) {
  | Some(mark) => selectMark(doc, here.id, mark)
  | None =>
    let from = Runs.back(here.content.text, offset)
    let content = Runs.splice(here.content, ~from, ~to=offset, ~inserted=none)
    settle({
      ...replace(doc, index, content),
      selection: caret(here.id, from, Runs.before(content, from)),
    })
  }
}

// Backspace or Delete on a rule held by a caret: an empty paragraph takes
// its place and its id.
let blanked = (doc: Doc.t, id: Doc.id) =>
  update(doc, indexOf(doc, id), block => {...block, form: Paragraph})

// Backspace. Over a range it removes the range, and on a rule it leaves an
// empty paragraph. At the start of a field it does what the field's form
// says, and at the start of a block of prose it joins as the form says.
// Elsewhere it removes what is before the caret.
let deleteBackward = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | _ if undoes(doc) =>
    switch doc.shortcut {
    | Some({typed}) => typed
    | None => doc
    }
  | None => doc
  | Some(selection) if !collapsed(selection) => deleteSelected(doc, selection)
  | Some({focus: {block}}) if bare(blockOf(doc, block)) => blanked(doc, block)
  | Some({focus: {block, offset}}) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    switch Behavior.ofForm(here.form) {
    | Fields(fields) =>
      let field = Fields.at(here.content.text, fields.parting, offset)
      offset == field.start ? backField(doc, index, fields, field) : backChar(doc, index, offset)
    | Prose(prose) => offset == 0 ? backStart(doc, index, prose) : backChar(doc, index, offset)
    }
  }

// Delete at the end of a block of prose joins the next block onto it. A
// block with fields joins nothing, and a rule is selected.
let forwardEnd = (doc: Doc.t, index) =>
  switch doc.blocks->Array.get(index + 1) {
  | Some(next) if bare(next) => caretOn(doc, next.id, 0)
  | Some(next) if fieldsOf(next) == None => join(doc, index + 1, ~side=First)
  | _ => doc
  }

// Delete inside a block. Before an atom it selects the atom. Elsewhere it
// removes the character after the caret.
let forwardChar = (doc: Doc.t, index, offset) => {
  let here = blockAt(doc, index)
  switch Runs.refStarting(here.content, offset) {
  | Some(mark) => selectMark(doc, here.id, mark)
  | None =>
    let to = Runs.forward(here.content.text, offset)
    let content = Runs.splice(here.content, ~from=offset, ~to, ~inserted=none)
    settle({
      ...replace(doc, index, content),
      selection: caret(here.id, offset, Runs.before(content, offset)),
    })
  }
}

// Delete. Over a range it removes the range, and on a rule it leaves an
// empty paragraph. At the end of a field it does what the field's form
// says, and at the end of a block of prose it joins the next block onto it.
// Elsewhere it removes what is after the caret.
let deleteForward = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) if !collapsed(selection) => deleteSelected(doc, selection)
  | Some({focus: {block}}) if bare(blockOf(doc, block)) => blanked(doc, block)
  | Some({focus: {block, offset}}) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    switch Behavior.ofForm(here.form) {
    | Fields(fields) =>
      let field = Fields.at(here.content.text, fields.parting, offset)
      offset == field.stop
        ? forwardField(doc, index, fields, field)
        : forwardChar(doc, index, offset)
    | Prose(_) if offset == here.content.text->String.length => forwardEnd(doc, index)
    | Prose(_) => forwardChar(doc, index, offset)
    }
  }

let trailingBlank = (text: string, offset) => {
  let stop = ref(offset)
  while stop.contents > 0 && Runs.blank(text, stop.contents - 1) {
    stop := stop.contents - 1
  }
  stop.contents
}

let leadingBlank = (text: string, offset) => {
  let start = ref(offset)
  while start.contents < text->String.length && Runs.blank(text, start.contents) {
    start := start.contents + 1
  }
  start.contents
}

// The starts of the lines of a code block's text from the line `lo` is in
// to the line `hi` is in.
let lineStarts = (text: string, ~lo, ~hi) => {
  let (first, _) = lineAround(text, lo)
  let (last, _) = lineAround(text, hi)
  let starts = [first]
  let at = ref(first)
  while at.contents < last {
    at := text->String.indexOfFrom("\n", at.contents) + 1
    starts->Array.push(at.contents)
  }
  starts
}

// Changes the start of each line from `lo`'s to `hi`'s in the code block at
// `index`: `cut(start)` is how many characters go there, and `put` what
// comes in their place. The selection moves with the text.
let reindent = (doc: Doc.t, index, ~lo, ~hi, ~cut, ~put) => {
  let here = blockAt(doc, index)
  let text = here.content.text
  let starts = lineStarts(text, ~lo, ~hi)
  let changes = starts->Array.map(start => (start, cut(start)))
  let out = ref("")
  let from = ref(0)
  changes->Array.forEach(((start, count)) => {
    out := out.contents ++ text->String.slice(~start=from.contents, ~end=start) ++ put
    from := start + count
  })
  out := out.contents ++ text->String.slice(~start=from.contents)
  let moved = offset =>
    changes->Array.reduce(offset, (moved, (start, count)) =>
      if offset < start {
        moved
      } else {
        moved + put->String.length - Math.Int.min(count, offset - start)
      }
    )
  let point = (point: Doc.point) => {...point, offset: moved(point.offset)}
  {
    ...replace(doc, index, plain(out.contents)),
    selection: doc.selection->Option.map(selection => {
      ...selection,
      anchor: point(selection.anchor),
      focus: point(selection.focus),
    }),
  }
}

let indent = "  "

// The spaces at the start of the line that starts at `start`, at most two.
let spacesAt = (text: string, start) => {
  let count = ref(0)
  while count.contents < 2 && text->String.charAt(start + count.contents) == " " {
    count := count.contents + 1
  }
  count.contents
}

// Tab in the code: two spaces at the caret, or at the start of each line a
// range touches.
let indentLines = (doc: Doc.t, index, selection: Doc.selection) => {
  let here = blockAt(doc, index)
  let lo = Math.Int.min(selection.anchor.offset, selection.focus.offset)
  let hi = Math.Int.max(selection.anchor.offset, selection.focus.offset)
  if collapsed(selection) {
    let text = here.content.text
    let offset = lo + indent->String.length
    {
      ...replace(
        doc,
        index,
        plain(text->String.slice(~start=0, ~end=lo) ++ indent ++ text->String.slice(~start=lo)),
      ),
      selection: caret(here.id, offset, []),
    }
  } else {
    reindent(doc, index, ~lo, ~hi, ~cut=_ => 0, ~put=indent)
  }
}

// Shift-Tab in the code: up to two spaces go from the start of each line the
// selection touches.
let outdentLines = (doc: Doc.t, index, selection: Doc.selection) => {
  let here = blockAt(doc, index)
  let lo = Math.Int.min(selection.anchor.offset, selection.focus.offset)
  let hi = Math.Int.max(selection.anchor.offset, selection.focus.offset)
  reindent(doc, index, ~lo, ~hi, ~cut=start => spacesAt(here.content.text, start), ~put="")
}

// The caret in the field after `field`, at its start or its end as the form
// says.
let toNext = (doc: Doc.t, here: Doc.block, fields: Behavior.fields, field: Fields.field) => {
  let next = Fields.nth(here.content.text, fields.parting, field.index + 1)
  caretAt(doc, here.id, fields.lands == AtStart ? next.start : next.stop)
}

// The caret at the start of the first block of the callout whose start is
// at `index`. A callout with no block takes an empty one, under `id`.
let intoCallout = (doc: Doc.t, index, ~id: Doc.id) =>
  if inAt(doc, index + 1) {
    caretOn(doc, blockAt(doc, index + 1).id, 0)
  } else {
    let first = {Doc.id, form: Paragraph, content: none, inCallout: true}
    {...splice(doc, ~from=index + 1, ~to=index + 1, [first]), selection: caret(id, 0, [])}
  }

// Tab goes to the next field, and in the last field does what the form
// says: it goes into the callout under `id`, indents the code, adds a
// column, or goes to the next row, adding one under `id` after the last.
// Over a range it changes nothing, but in the code it indents every line the
// range touches. Anywhere else Tab changes nothing.
let tab = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | Some({anchor, focus} as selection) if anchor.block == focus.block =>
    let index = indexOf(doc, focus.block)
    let here = blockAt(doc, index)
    let lo = Math.Int.min(anchor.offset, focus.offset)
    switch fieldsOf(here) {
    | Some(fields) =>
      let field = Fields.at(here.content.text, fields.parting, lo)
      let last = Fields.isLast(here.content.text, field)
      switch (last, fields.last, collapsed(selection)) {
      | (false, _, true) => toNext(doc, here, fields, field)
      | (true, Indents, _) => indentLines(doc, index, selection)
      | (true, Opens, true) => intoCallout(doc, index, ~id)
      | (true, Widens, true) =>
        let doc = addColumn(doc, headerOf(doc, index), ~at=field.index + 1)
        cellStart(doc, here.id, field.index + 1)
      | (true, Wraps, true) =>
        index == lastRowOf(doc, headerOf(doc, index))
          ? rowUnder(doc, index, ~id, ~column=0)
          : cellEnd(doc, blockAt(doc, index + 1).id, 0)
      | _ => doc
      }
    | None => doc
    }
  | _ => doc
  }

// Shift-Tab goes to the end of the field before. Where Tab indents it takes
// the indent off the lines, but from the start of the last field it goes
// back to the field before. From the first cell of a row it goes to the end
// of the row above, or of the header. In a block of a callout it goes to the
// end of the callout's start. Anywhere else it changes nothing.
let shiftTab = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | Some({anchor, focus} as selection) if anchor.block == focus.block =>
    let index = indexOf(doc, focus.block)
    let here = blockAt(doc, index)
    let lo = Math.Int.min(anchor.offset, focus.offset)
    switch fieldsOf(here) {
    | Some(fields) =>
      let field = Fields.at(here.content.text, fields.parting, lo)
      let atStart = collapsed(selection) && lo == field.start
      if fields.last == Indents && Fields.isLast(here.content.text, field) && !atStart {
        outdentLines(doc, index, selection)
      } else if collapsed(selection) && field.index > 0 {
        caretAt(doc, here.id, field.start - 1)
      } else if collapsed(selection) && fields.last == Wraps {
        let above = blockAt(doc, index - 1)
        caretAt(doc, above.id, above.content.text->String.length)
      } else {
        doc
      }
    | None if collapsed(selection) =>
      switch startOf(doc, index) {
      | Some(at) =>
        let start = blockAt(doc, at)
        caretOn(doc, start.id, start.content.text->String.length)
      | None => doc
      }
    | None => doc
    }
  | _ => doc
  }

let kindAt = (doc: Doc.t, index, ~kind) =>
  switch blockAt(doc, index).form {
  | Callout(callout) => update(doc, index, here => {...here, form: Callout({...callout, kind})})
  | _ => doc
  }

// The kind of the callout whose start is `id`.
let kind = (doc: Doc.t, ~id: Doc.id, ~kind: string): Doc.t => kindAt(doc, indexOf(doc, id), ~kind)

// The kind of the callout the caret is in.
let kindHere = (doc: Doc.t, ~kind: string): Doc.t =>
  switch doc.selection->Option.flatMap(({focus}) => startOf(doc, indexOf(doc, focus.block))) {
  | Some(index) => kindAt(doc, index, ~kind)
  | None => doc
  }

// Removes the callout whose start is `id`, with every block in it, as one
// edit. The caret goes to the start of the block after it, or else to the
// end of the block before. A callout alone in the document leaves an empty
// paragraph, which keeps the start's id. Any other block changes nothing.
let removeCallout = (doc: Doc.t, ~id: Doc.id): Doc.t => {
  let start = indexOf(doc, id)
  let stop = lastOf(doc, start, Doc.isIn) + 1
  let removed = splice(doc, ~from=start, ~to=stop, [])
  switch (doc.blocks->Array.get(stop), doc.blocks->Array.get(start - 1)) {
  | _ if !startAt(doc, start) => doc
  | (Some(after), _) => caretAt(removed, after.id, 0)
  | (None, Some(before)) => caretAt(removed, before.id, before.content.text->String.length)
  | (None, None) => {
      ...splice(doc, ~from=start, ~to=stop, [{id, form: Paragraph, content: none}]),
      selection: caret(id, 0, []),
    }
  }
}

// A paragraph under the block at `index`, under `id`, in the callout the
// block is in, with the caret.
let paragraphAfter = (doc: Doc.t, index, ~id: Doc.id) => {
  let paragraph = {
    Doc.id,
    form: Paragraph,
    content: plain(""),
    inCallout: ?blockAt(doc, index).inCallout,
  }
  {...splice(doc, ~from=index + 1, ~to=index + 1, [paragraph]), selection: caret(id, 0, [])}
}

// A new line, with the spaces at the start of the line it leaves. In a
// field before the last the caret goes on as Tab takes it.
let newline = (doc: Doc.t, index, fields: Behavior.fields, ~offset) => {
  let here = blockAt(doc, index)
  let text = here.content.text
  let field = Fields.at(text, fields.parting, offset)
  if !Fields.isLast(text, field) {
    toNext(doc, here, fields, field)
  } else {
    let (start, _) = lineAround(text, offset)
    let spaces = ref(0)
    while start + spaces.contents < offset && text->String.charAt(start + spaces.contents) == " " {
      spaces := spaces.contents + 1
    }
    let inserted = "\n" ++ " "->String.repeat(spaces.contents)
    let content = plain(
      text->String.slice(~start=0, ~end=offset) ++ inserted ++ text->String.slice(~start=offset),
    )
    {
      ...replace(doc, index, content),
      selection: caret(here.id, offset + inserted->String.length, []),
    }
  }
}

// Enter in a block of lines. On a last line that holds nothing but spaces,
// after another line, the line goes and a paragraph under the block takes
// `id`. Otherwise it makes a new line.
let enterLine = (doc: Doc.t, index, fields: Behavior.fields, ~offset, ~id: Doc.id) => {
  let text = blockAt(doc, index).content.text
  let body = Fields.at(text, fields.parting, text->String.length)
  let (start, stop) = lineAround(text, offset)
  let blank = text->String.slice(~start, ~end=stop)->String.trim == ""
  if stop == text->String.length && start > body.start && blank {
    let doc = replace(doc, index, plain(text->String.slice(~start=0, ~end=start - 1)))
    paragraphAfter(doc, index, ~id)
  } else {
    newline(doc, index, fields, ~offset)
  }
}

// Cmd-Enter in a block that Enter does not leave, a code block or a table:
// a paragraph under it, under `id`, from any line or cell. Anywhere else it
// changes nothing.
let below = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | Some({focus}) =>
    let index = indexOf(doc, focus.block)
    switch fieldsOf(blockAt(doc, index)) {
    | Some({enter: Lines}) => paragraphAfter(doc, index, ~id)
    | Some({enter: Down}) => paragraphAfter(doc, lastRowOf(doc, headerOf(doc, index)), ~id)
    | _ => doc
    }
  | None => doc
  }

// Enter in a table: to the end of the cell below. From the last cell of a
// row, and from any cell of the last row, a new row under it, with the caret
// in its first cell. An empty last row goes, and a paragraph under the table
// takes `id`.
let enterCell = (doc: Doc.t, index, ~cell: Table.cell, ~id: Doc.id) => {
  let here = blockAt(doc, index)
  let isLastRow = index == lastRowOf(doc, headerOf(doc, index))
  if isLastRow && Doc.isRow(here) && Table.isEmpty(here.content) {
    paragraphAfter(dropped(doc, index), index - 1, ~id)
  } else if isLastRow || Fields.isLast(here.content.text, cell) {
    rowUnder(doc, index, ~id, ~column=0)
  } else {
    cellEnd(doc, blockAt(doc, index + 1).id, cell.index)
  }
}

// Enter in prose. An empty item or task leaves the list: it turns into prose
// and nothing splits. An empty last block of a callout leaves the callout,
// and so does a last block from its start when another block stays in the
// callout. Otherwise the block splits: the first half keeps its id, the
// second takes `id`, and the spaces at the seam go.
let splitProse = (doc: Doc.t, index, ~offset, ~id: Doc.id) => {
  let here = blockAt(doc, index)
  let content = here.content
  if Doc.isListed(here.form) && content.text == "" {
    update(doc, index, here => {...here, form: Paragraph})
  } else if (
    Doc.isIn(here) &&
    !inAt(doc, index + 1) &&
    (content.text == "" || (offset == 0 && inAt(doc, index - 1)))
  ) {
    update(doc, index, here => {...here, inCallout: ?None})
  } else {
    let first = Runs.slice(content, ~from=0, ~to=trailingBlank(content.text, offset))
    let second = Runs.slice(
      content,
      ~from=leadingBlank(content.text, offset),
      ~to=content.text->String.length,
    )
    let (firstForm, secondForm) = Behavior.halves(
      here.form,
      ~moved=first.text == "" && second.text != "",
    )
    let blocks = [
      {...here, form: firstForm, content: first},
      {...here, id, form: secondForm, content: second},
    ]
    {...splice(doc, ~from=index, ~to=index + 1, blocks), selection: caret(id, 0, [])}
  }
}

// Enter. A block with fields does what its form says: it goes on as Tab
// does, makes a new line, or goes down a column. Prose splits, and the
// second half takes `id`. Over a range the range goes first, but where
// Enter goes down a column the text stays and Enter goes from the range's
// end. A whole block held alone stays, and an empty paragraph under it
// takes `id`.
let rec split = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch (doc.selection, heldAlone(doc)) {
  | (None, _) => doc
  | (_, Some(held)) => paragraphAfter(doc, indexOf(doc, held), ~id)
  | (Some(selection), None) if !collapsed(selection) =>
    let (_, stop) = ordered(doc, selection)
    switch fieldsOf(blockOf(doc, stop.block)) {
    | Some({enter: Down}) => split({...doc, selection: caret(stop.block, stop.offset, [])}, ~id)
    | _ => split(deleteRange(doc, selection), ~id)
    }
  | (Some({focus: {block, offset}}), None) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    switch fieldsOf(here) {
    | Some({enter: Down, parting}) =>
      enterCell(doc, index, ~cell=Fields.at(here.content.text, parting, offset), ~id)
    | Some({enter: Lines} as fields) => enterLine(doc, index, fields, ~offset, ~id)
    | Some({enter: Tabs}) => tab(doc, ~id)
    | None => splitProse(doc, index, ~offset, ~id)
    }
  }

// The span of `old` that `text` changed, and what stands there now. The
// diff stays inside the reach of the old selection, from `lo` to `hi`, and
// of the new one, so a letter typed beside its twin lands where the caret
// was, and a backspace beside its twin removes the letter before the caret.
let changedSpan = (old: string, text: string, ~lo, ~hi, ~anchor, ~focus) => {
  let oldLength = old->String.length
  let newLength = text->String.length
  let prefix = Diff.commonPrefix(old, text, ~max=Math.Int.min(lo, Math.Int.min(anchor, focus)))
  let suffix = Diff.commonSuffix(
    old,
    text,
    ~max=Math.Int.min(
      Math.Int.min(oldLength - hi, newLength - Math.Int.max(anchor, focus)),
      Math.Int.min(oldLength, newLength) - prefix,
    ),
  )
  (prefix, oldLength - suffix, text->String.slice(~start=prefix, ~end=newLength - suffix))
}

// The marks of text typed over the span from `from` to `to`. Inserted text
// takes the pending marks; text that replaces a span takes the marks of its
// first character. Typed text is never a reference: what replaces a
// selected atom is text. A block that holds no mark gives none. Any
// character extends a bold, an italic or a code run; only a closing
// marker, as a shortcut, ends it.
let typedMarks = (here: Doc.block, ~from, ~to, ~pending) =>
  Behavior.marks(here.form)
    ? (to > from ? Runs.at(here.content, from) : pending)->Array.filter(k => !Runs.isRef(k))
    : []

// The browser's input event: the block holding the focus, as the browser
// left it. `text` is the block's whole plain text and `anchor` and `focus`
// the selection inside it. The model diffs the old text against the new one
// to find the span that changed, so marks move with it. Composition, dead
// keys and autocorrect all land here. Text typed over a whole block held
// alone changes nothing: no letter replaces its reference.
let input = (doc: Doc.t, ~text: string, ~anchor: int, ~focus: int): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(_) if heldAlone(doc) != None => doc
  | Some(selection) =>
    let id = selection.focus.block
    let index = indexOf(doc, id)
    let here = blockAt(doc, index)
    let (lo, hi) =
      selection.anchor.block == id
        ? (
            Math.Int.min(selection.anchor.offset, selection.focus.offset),
            Math.Int.max(selection.anchor.offset, selection.focus.offset),
          )
        : (selection.focus.offset, selection.focus.offset)
    let (from, to, inserted) = changedSpan(here.content.text, text, ~lo, ~hi, ~anchor, ~focus)
    let kinds = typedMarks(here, ~from, ~to, ~pending=selection.pending)
    let content = Runs.splice(
      here.content,
      ~from,
      ~to,
      ~inserted={text: inserted, marks: Runs.over(kinds, ~start=0, ~stop=inserted->String.length)},
    )
    let pending = inserted == "" ? Runs.before(content, focus) : kinds
    settle({
      ...replace(doc, index, content),
      selection: Some({
        anchor: {block: id, offset: anchor},
        focus: {block: id, offset: focus},
        pending,
      }),
    })
  }

// Text typed over a range the browser cannot type over, across blocks or
// cells: the range goes as Backspace takes it, and `data` lands at the
// caret it leaves. Over a whole block held alone, it changes nothing.
let typeOver = (doc: Doc.t, ~data: option<string>): Doc.t =>
  if heldAlone(doc) != None {
    doc
  } else {
    let joined = deleteBackward(doc)
    switch (data, joined.selection) {
    | (Some(data), Some({focus})) =>
      let text = blockOf(joined, focus.block).content.text
      let typed =
        text->String.slice(~start=0, ~end=focus.offset) ++
        data ++
        text->String.slice(~start=focus.offset)
      let offset = focus.offset + data->String.length
      input(joined, ~text=typed, ~anchor=offset, ~focus=offset)
    | _ => joined
    }
  }

// The text of a block with `line` in place of the line around `offset`,
// and where that line starts. The fields of a callout's start, a code
// block's lines, a row's cells and the lines of a block of prose are lines
// of its text.
let lineInto = (block: Doc.block, ~offset, ~line) => {
  let text = block.content.text
  let (start, stop) = lineAround(text, offset)
  (text->String.slice(~start=0, ~end=start) ++ line ++ text->String.slice(~start=stop), start)
}

// The span a selection covers in one block, by index.
let spanIn = (doc: Doc.t, selection: Doc.selection, index) => {
  let (start, stop) = ordered(doc, selection)
  let from = indexOf(doc, start.block)
  let to = indexOf(doc, stop.block)
  if index < from || index > to {
    None
  } else {
    let length = blockAt(doc, index).content.text->String.length
    Some((index == from ? start.offset : 0, index == to ? stop.offset : length))
  }
}

// Applies `change` to the span of every block the selection covers.
let overSelection = (doc: Doc.t, selection, change) =>
  doc.blocks->Array.reduceWithIndex(doc, (doc, block, index) =>
    switch spanIn(doc, selection, index) {
    | Some((from, to)) if Behavior.marks(block.form) =>
      replace(doc, index, change(blockAt(doc, index).content, ~from, ~to))
    | _ => doc
    }
  )

// Toggles a mark over the selection. Over a caret it changes the pending
// marks. Over a range it removes the mark when every unit holds it and adds
// it otherwise, skipping code spans. Code drives bold and italic out of its
// span. The selection stays.
let toggle = (doc: Doc.t, ~mark: string): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) if collapsed(selection) && plainHolds(doc, selection.focus) => doc
  | Some(selection) if collapsed(selection) =>
    let kind = kindOf(mark)
    let pending = Runs.has(selection.pending, kind)
      ? selection.pending->Array.filter(k => k != kind)
      : Runs.sorted(selection.pending->Array.concat([kind]))
    {...doc, selection: Some({...selection, pending})}
  | Some(selection) =>
    let kind = kindOf(mark)
    let all = doc.blocks->Array.everyWithIndex((block, index) =>
      switch spanIn(doc, selection, index) {
      | Some((from, to)) if Behavior.marks(block.form) =>
        Runs.covered(block.content, ~from, ~to, kind)
      | _ => true
      }
    )
    overSelection(doc, selection, (content, ~from, ~to) =>
      if all {
        Runs.remove(content, ~from, ~to, kind)
      } else if kind == Code {
        content
        ->Runs.remove(~from, ~to, Bold)
        ->Runs.remove(~from, ~to, Italic)
        ->Runs.add(~from, ~to, Code)
      } else {
        Runs.add(content, ~from, ~to, kind)
      }
    )
  }

// Wraps the selection in a link to `href`, in place of any link it held.
// On a caret the link becomes pending.
let link = (doc: Doc.t, ~href: string): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) if collapsed(selection) && plainHolds(doc, selection.focus) => doc
  | Some(selection) if collapsed(selection) =>
    let pending = Runs.sorted(
      selection.pending->Array.filter(kind => !Runs.isLink(kind))->Array.concat([Link(href)]),
    )
    {...doc, selection: Some({...selection, pending})}
  | Some(selection) =>
    overSelection(doc, selection, (content, ~from, ~to) => {
      let marks = content.marks->Array.flatMap(mark =>
        if !Runs.isLink(mark.kind) || mark.stop <= from || mark.start >= to {
          [mark]
        } else {
          let left = mark.start < from ? [{...mark, stop: from}] : []
          let right = mark.stop > to ? [{...mark, start: to}] : []
          left->Array.concat(right)
        }
      )
      Runs.normalize({
        ...content,
        marks: marks->Array.concat([{kind: Link(href), start: from, stop: to}]),
      })
    })
  }

// A link in a block: the span of its mark and its address.
type linked = {block: Doc.id, start: int, stop: int, href: string}

// The link that holds the caret. A caret holds a link it falls strictly
// inside, and a link at whose edge it sits when its pending marks hold that
// link. A range holds no link.
let linkAt = (doc: Doc.t): option<linked> =>
  switch doc.selection {
  | Some(selection) if collapsed(selection) =>
    let {block, offset} = selection.focus
    Doc.block(doc, block)->Option.flatMap(found =>
      found.content.marks->Array.findMap(mark =>
        switch mark.kind {
        | Link(href)
          if (mark.start < offset && offset < mark.stop) ||
            ((offset == mark.start || offset == mark.stop) &&
              Runs.has(selection.pending, mark.kind)) =>
          Some({block, start: mark.start, stop: mark.stop, href})
        | _ => None
        }
      )
    )
  | _ => None
  }

let holdsLink = (doc: Doc.t, ~block, ~start, ~stop) =>
  linkAt(doc)->Option.mapOr(false, held =>
    held.block == block && held.start == start && held.stop == stop
  )

// The link from `start` to `stop` in a block, given a new address. The
// selection stays.
let relink = (doc: Doc.t, ~block: Doc.id, ~start, ~stop, ~href: string): Doc.t => {
  let index = indexOf(doc, block)
  let content = blockAt(doc, index).content
  let marks =
    content.marks->Array.map(mark =>
      Runs.isLink(mark.kind) && mark.start == start && mark.stop == stop
        ? {...mark, kind: Link(href)}
        : mark
    )
  let holds = holdsLink(doc, ~block, ~start, ~stop)
  let doc = replace(doc, index, Runs.normalize({...content, marks}))
  switch doc.selection {
  | Some(selection) if holds =>
    let pending = selection.pending->Array.map(kind => Runs.isLink(kind) ? Doc.Link(href) : kind)
    {...doc, selection: Some({...selection, pending})}
  | _ => doc
  }
}

// The link from `start` to `stop` in a block removed, its words kept. The
// caret stays where it was.
let unlink = (doc: Doc.t, ~block: Doc.id, ~start, ~stop): Doc.t => {
  let index = indexOf(doc, block)
  let content = blockAt(doc, index).content
  let marks =
    content.marks->Array.filter(mark =>
      !(Runs.isLink(mark.kind) && mark.start == start && mark.stop == stop)
    )
  let holds = holdsLink(doc, ~block, ~start, ~stop)
  let doc = replace(doc, index, Runs.normalize({...content, marks}))
  switch doc.selection {
  | Some(selection) if holds =>
    let pending = selection.pending->Array.filter(kind => !Runs.isLink(kind))
    {...doc, selection: Some({...selection, pending})}
  | _ => doc
  }
}

// Places the selection where a click or a drag put it. A caret takes the
// marks of its place, and never sits inside an atom: it steps out of a
// reference, forward unless told otherwise. A range holds no pending marks,
// and holds whole blocks whole. A selection placed in the blocks closes the
// box.
let select = (doc: Doc.t, ~anchor: Doc.point, ~focus: Doc.point, ~forward=true): Doc.t => {
  let content = blockAt(doc, indexOf(doc, focus.block)).content
  let (anchor, focus) =
    anchor == focus
      ? {
          let offset = Runs.snap(content, focus.offset, ~forward)
          ({...focus, offset}, {...focus, offset})
        }
      : (anchor, focus)
  let pending = anchor == focus ? Runs.placed(content, focus.offset) : []
  {...doc, selection: Some(holdWhole(doc, {anchor, focus, pending})), editing: None}
}

// The block `id` selected whole, from its start to its end.
let selectWhole = (doc: Doc.t, id: Doc.id) => {
  let stop = blockOf(doc, id).content.text->String.length
  select(doc, ~anchor={block: id, offset: 0}, ~focus={block: id, offset: stop})
}

let placeAt = (doc: Doc.t, point: Doc.point, ~forward=true) =>
  select(doc, ~anchor=point, ~focus=point, ~forward)

// Selects the cells from the anchor's cell to the focus's, as a drag with
// Alt does. Two points that are not in one table change nothing.
let selectCells = (doc: Doc.t, ~anchor: Doc.point, ~focus: Doc.point): Doc.t => {
  let selection: Doc.selection = {anchor, focus, pending: [], cells: true}
  cellsOf(doc, selection) != None ? {...doc, selection: Some(selection), editing: None} : doc
}

// Moves the focus of the selection to a point, as a Shift+click does. The
// anchor stays; with no selection, the point is the anchor too. A focus in
// the whole block that holds the anchor selects that block whole. Selected
// cells stay cells, and a focus outside their table leaves them as they
// are.
let focus = (doc: Doc.t, point: Doc.point): Doc.t => {
  let anchor = doc.selection->Option.mapOr(point, selection => selection.anchor)
  if selectedCells(doc) != None {
    selectCells(doc, ~anchor, ~focus=point)
  } else if anchor.block == point.block && Behavior.whole(blockOf(doc, point.block).form) {
    selectWhole(doc, point.block)
  } else {
    select(doc, ~anchor, ~focus=point)
  }
}

// Whether an atom enters: the host says by its format. A reference to no
// atom never enters.
type enters = Doc.atom => bool

let entering = (doc: Doc.t, ~enters: enters, id: Doc.id) =>
  doc.atoms->Dict.get(id)->Option.mapOr(false, enters)

// Opens the box of an atom at an offset of its text, the end when none is
// given. The block selection stays where it is. The box edits a value that
// is a string, and opens on no other.
let enter = (doc: Doc.t, ~id: Doc.id, ~offset=?): Doc.t =>
  switch doc.atoms->Dict.get(id)->Option.flatMap(Doc.textOf) {
  | Some(text) => {
      ...doc,
      editing: Some({atom: id, offset: offset->Option.getOr(text->String.length)}),
    }
  | None => doc
  }

// The reference the box was entered from: the one beside the block caret.
let entered = (doc: Doc.t, id: Doc.id) =>
  switch doc.selection {
  | Some({focus: {block, offset}}) =>
    let content = blockAt(doc, indexOf(doc, block)).content
    content.marks
    ->Array.find(mark => mark.kind == Ref(id) && (mark.start == offset || mark.stop == offset))
    ->Option.map(mark => (block, mark))
  | None => None
  }

// Closes the box and lands the caret beside the atom, after it unless told
// otherwise. Escape lands after.
let leave = (doc: Doc.t, ~after=true): Doc.t =>
  switch doc.editing {
  | None => doc
  | Some({atom}) =>
    switch entered(doc, atom) {
    | Some((block, mark)) => placeAt(doc, {block, offset: after ? mark.stop : mark.start})
    | None => {...doc, editing: None}
    }
  }

// Moves the caret one character forward and places it there. At the end of
// a block it moves to the start of the next one. A range collapses to its
// end. Before an atom that enters, it opens the box at the start of the
// source; inside the box it moves through the source, and at its end it
// leaves after the atom. Any other atom is stepped over whole.
let right = (doc: Doc.t, ~enters: enters): Doc.t =>
  switch (doc.editing, doc.selection) {
  | (Some({atom, offset}), _) =>
    switch doc.atoms->Dict.get(atom)->Option.flatMap(Doc.textOf) {
    | Some(text) if offset < text->String.length =>
      enter(doc, ~id=atom, ~offset=Runs.forward(text, offset))
    | _ => leave(doc, ~after=true)
    }
  | (None, None) => doc
  | (None, Some(selection)) if !collapsed(selection) =>
    let (_, stop) = ordered(doc, selection)
    placeAt(doc, stop)
  | (None, Some({focus: {block, offset}})) =>
    let index = indexOf(doc, block)
    let content = blockAt(doc, index).content
    switch Runs.refStarting(content, offset) {
    | Some({kind: Ref(id)}) if entering(doc, ~enters, id) => enter(doc, ~id, ~offset=0)
    | _ =>
      if offset < content.text->String.length {
        placeAt(doc, {block, offset: Runs.forward(content.text, offset)})
      } else {
        switch doc.blocks->Array.get(index + 1) {
        | Some(next) => placeAt(doc, {block: next.id, offset: 0})
        | None => doc
        }
      }
    }
  }

// Up or Down beside a whole block, `by` -1 or 1. A caret next to a whole
// block selects it whole. A whole block held alone selects the next block
// whole when it is whole too, and puts the caret at its near edge when it
// is not.
let pastWhole = (doc: Doc.t, selection: Doc.selection, ~by) => {
  let index = indexOf(doc, selection.focus.block)
  switch (heldAlone(doc), doc.blocks->Array.get(index + by)) {
  | (held, Some(next)) if Behavior.whole(next.form) && (held != None || collapsed(selection)) =>
    selectWhole(doc, next.id)
  | (Some(_), Some(next)) => caretAt(doc, next.id, by > 0 ? 0 : next.content.text->String.length)
  | _ => doc
  }
}

// Up in a table: the end of the cell above, and from the header the end of
// the block before. In prose, Up beside a whole block.
let up = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | Some({focus: {block, offset} as focus}) if tableHolds(doc, focus) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    if Doc.isRow(here) {
      cellEnd(doc, blockAt(doc, index - 1).id, Table.at(here.content.text, offset).index)
    } else if index > 0 {
      let above = blockAt(doc, index - 1)
      caretAt(doc, above.id, above.content.text->String.length)
    } else {
      doc
    }
  | Some(selection) => pastWhole(doc, selection, ~by=-1)
  | None => doc
  }

// Down in a table: the end of the cell below, and from the last row the
// start of the block after. In prose, Down beside a whole block.
let down = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | Some({focus: {block, offset} as focus}) if tableHolds(doc, focus) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    switch doc.blocks->Array.get(index + 1) {
    | Some(next) if Doc.isRow(next) =>
      cellEnd(doc, next.id, Table.at(here.content.text, offset).index)
    | Some(next) => caretAt(doc, next.id, 0)
    | None => doc
    }
  | Some(selection) => pastWhole(doc, selection, ~by=1)
  | None => doc
  }

// Whether both ends of the selection are in one table.
let inOneTable = (doc: Doc.t) =>
  switch doc.selection {
  | Some({anchor, focus}) =>
    tableHolds(doc, anchor) &&
    tableHolds(doc, focus) &&
    headerOf(doc, indexOf(doc, anchor.block)) == headerOf(doc, indexOf(doc, focus.block))
  | None => false
  }

// Shift+Up and Shift+Down in a table select cells, as a spreadsheet does:
// the anchor's cell stays, and the focus goes to the cell one row up or
// down, in its column. A caret or a range in the table starts from its
// cells. Past the header or the last row the selection stays as it is.
let shiftRow = (doc: Doc.t, ~by): Doc.t =>
  switch doc.selection {
  | Some({anchor, focus}) if inOneTable(doc) =>
    let index = indexOf(doc, focus.block)
    let column = Table.at(blockAt(doc, index).content.text, focus.offset).index
    let moves =
      by < 0
        ? Doc.isRow(blockAt(doc, index))
        : doc.blocks->Array.get(index + 1)->Option.mapOr(false, Doc.isRow)
    if moves {
      let row = blockAt(doc, index + by)
      let offset = Table.nth(row.content.text, column).stop
      selectCells(doc, ~anchor, ~focus={block: row.id, offset})
    } else {
      doc
    }
  | _ => doc
  }

let shiftUp = (doc: Doc.t): Doc.t => shiftRow(doc, ~by=-1)

let shiftDown = (doc: Doc.t): Doc.t => shiftRow(doc, ~by=1)

// The row and the column that hold the selection's focus, in a table.
let inTable = (doc: Doc.t) =>
  switch doc.selection {
  | Some({focus: {block, offset} as focus}) if tableHolds(doc, focus) =>
    let index = indexOf(doc, block)
    Some((index, Table.at(blockAt(doc, index).content.text, offset).index))
  | _ => None
  }

// An empty row under the caret's, with the caret in its column.
let rowBelow = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch inTable(doc) {
  | Some((index, column)) => rowUnder(doc, index, ~id, ~column)
  | None => doc
  }

// Shift-Enter: in a block of lines, a paragraph or a block of a list a new
// line, and the caret stays in the block; over a range the range goes
// first. In a table an empty row under the caret's, with the caret in its
// first cell. Anywhere else it changes nothing, and so in a block editor,
// whose host takes its markdown as one line.
let rec lineBreak = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | Some({focus} as selection) =>
    let index = indexOf(doc, focus.block)
    let here = blockAt(doc, index)
    let breaks = Behavior.breaks(here.form) && !Doc.isBlock(doc)
    switch fieldsOf(here) {
    | Some({enter: Lines}) if !collapsed(selection) => lineBreak(deleteRange(doc, selection), ~id)
    | Some({enter: Lines} as fields) => newline(doc, index, fields, ~offset=focus.offset)
    | Some({enter: Down}) => rowUnder(doc, index, ~id, ~column=0)
    | None if breaks && !collapsed(selection) => lineBreak(deleteRange(doc, selection), ~id)
    | None if breaks =>
      let text = here.content.text
      let offset = focus.offset
      let typed =
        text->String.slice(~start=0, ~end=offset) ++ "\n" ++ text->String.slice(~start=offset)
      input(doc, ~text=typed, ~anchor=offset + 1, ~focus=offset + 1)
    | _ => doc
    }
  | None => doc
  }

// An empty row over the caret's, with the caret in its column. Nothing goes
// over the header.
let rowAbove = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch inTable(doc) {
  | Some((index, column)) if Doc.isRow(blockAt(doc, index)) =>
    cellStart(rowAfter(doc, index - 1, newRow(doc, headerOf(doc, index), ~id)), id, column)
  | _ => doc
  }

// An empty column at `offset` from the caret's, with the caret in its cell.
let columnAt = (doc: Doc.t, ~offset) =>
  switch inTable(doc) {
  | Some((index, column)) =>
    let at = column + offset
    cellStart(addColumn(doc, headerOf(doc, index), ~at), blockAt(doc, index).id, at)
  | None => doc
  }

let columnRight = (doc: Doc.t): Doc.t => columnAt(doc, ~offset=1)

let columnLeft = (doc: Doc.t): Doc.t => columnAt(doc, ~offset=0)

// Removes the caret's row. The caret stays in its column, in the row that
// takes its place, or else in the row above. The header stays.
let deleteRow = (doc: Doc.t): Doc.t =>
  switch inTable(doc) {
  | Some((index, column)) if Doc.isRow(blockAt(doc, index)) =>
    switch doc.blocks->Array.get(index + 1) {
    | Some(next) if Doc.isRow(next) => cellEnd(dropped(doc, index), next.id, column)
    | _ => cellEnd(dropped(doc, index), blockAt(doc, index - 1).id, column)
    }
  | _ => doc
  }

// Removes the caret's column. The caret stays in its row, in the column that
// takes its place, or else in the column before. The only column takes the
// table with it.
let deleteColumn = (doc: Doc.t): Doc.t =>
  switch inTable(doc) {
  | Some((index, column)) =>
    let here = blockAt(doc, index)
    let header = headerOf(doc, index)
    let count = Table.count(here.content.text)
    if count == 1 {
      tableGone(doc, header)
    } else {
      cellEnd(
        removeColumn(doc, header, ~at=column),
        here.id,
        column + 1 < count ? column : column - 1,
      )
    }
  | None => doc
  }

// Moves the caret one character back, the mirror of `right`.
let left = (doc: Doc.t, ~enters: enters): Doc.t =>
  switch (doc.editing, doc.selection) {
  | (Some({atom, offset}), _) =>
    switch doc.atoms->Dict.get(atom)->Option.flatMap(Doc.textOf) {
    | Some(text) if offset > 0 => enter(doc, ~id=atom, ~offset=Runs.back(text, offset))
    | _ => leave(doc, ~after=false)
    }
  | (None, None) => doc
  | (None, Some(selection)) if !collapsed(selection) =>
    let (start, _) = ordered(doc, selection)
    placeAt(doc, start)
  | (None, Some({focus: {block, offset}})) =>
    let index = indexOf(doc, block)
    let content = blockAt(doc, index).content
    switch Runs.refEnding(content, offset) {
    | Some({kind: Ref(id)}) if entering(doc, ~enters, id) => enter(doc, ~id)
    | _ =>
      if offset > 0 {
        placeAt(doc, {block, offset: Runs.back(content.text, offset)}, ~forward=false)
      } else {
        switch index > 0 ? Some(blockAt(doc, index - 1)) : None {
        | Some(previous) =>
          placeAt(doc, {block: previous.id, offset: previous.content.text->String.length})
        | None => doc
        }
      }
    }
  }

// One step of a range end, `by` -1 or 1, as Left or Right moves the caret.
// The edge between two cells or two rows of one table is no character, so
// the step passes it and takes the character beyond. A range end never
// enters an atom's box: it steps over the atom whole.
let rec stepFocus = (doc: Doc.t, point: Doc.point, ~by): Doc.point => {
  let placed = {...doc, selection: Some({anchor: point, focus: point, pending: []}), editing: None}
  let enters = _ => false
  let moved = (by < 0 ? left(placed, ~enters) : right(placed, ~enters)).selection
  let next = moved->Option.mapOr(point, selection => selection.focus)
  let edge =
    tableHolds(doc, point) &&
    tableHolds(doc, next) &&
    headerOf(doc, indexOf(doc, point.block)) == headerOf(doc, indexOf(doc, next.block)) &&
    (next.block != point.block ||
      blockOf(doc, point.block).content.text->String.slice(
        ~start=Math.Int.min(point.offset, next.offset),
        ~end=Math.Int.max(point.offset, next.offset),
      ) == Fields.separator)
  edge ? stepFocus(doc, next, ~by) : next
}

// Shift+Left and Shift+Right in a table, `by` -1 or 1: the anchor stays and
// the focus moves one character. Selected cells, and a focus outside a
// table, change nothing.
let shiftCharacter = (doc: Doc.t, ~by): Doc.t =>
  switch doc.selection {
  | Some({anchor, focus}) if tableHolds(doc, focus) && selectedCells(doc) == None =>
    select(doc, ~anchor, ~focus=stepFocus(doc, focus, ~by), ~forward=by > 0)
  | _ => doc
  }

let shiftLeft = (doc: Doc.t): Doc.t => shiftCharacter(doc, ~by=-1)

let shiftRight = (doc: Doc.t): Doc.t => shiftCharacter(doc, ~by=1)

// Cmd+Shift+Left and Cmd+Shift+Right in a table, `by` -1 or 1. The anchor
// stays. A focus inside its cell goes to the cell's start or end. A focus
// already there, or selected cells, select cells: the focus's cell moves one
// column in its row. Past the first or last column the selection stays.
let shiftCell = (doc: Doc.t, ~by): Doc.t =>
  switch doc.selection {
  | Some({anchor, focus}) if tableHolds(doc, focus) =>
    let text = blockOf(doc, focus.block).content.text
    let cell = Table.at(text, focus.offset)
    let edge = by < 0 ? cell.start : cell.stop
    let column = cell.index + by
    if selectedCells(doc) == None && focus.offset != edge {
      select(doc, ~anchor, ~focus={...focus, offset: edge}, ~forward=by > 0)
    } else if column < 0 || column >= Table.count(text) {
      doc
    } else {
      let next = Table.nth(text, column)
      selectCells(doc, ~anchor, ~focus={...focus, offset: by < 0 ? next.start : next.stop})
    }
  | _ => doc
  }

let cmdShiftLeft = (doc: Doc.t): Doc.t => shiftCell(doc, ~by=-1)

let cmdShiftRight = (doc: Doc.t): Doc.t => shiftCell(doc, ~by=1)

// A numbered item that moves takes the number of the place it moves to,
// when a numbered item stood there.
let moveBlocks = (doc: Doc.t, ~from, ~to, ~by): Doc.t => {
  let moved = doc.blocks->Array.slice(~start=from, ~end=to + 1)
  let rest = doc.blocks->Array.toSpliced(~start=from, ~remove=to + 1 - from, ~insert=[])
  let blocks =
    rest
    ->Array.toSpliced(~start=from + by, ~remove=0, ~insert=moved)
    ->Array.mapWithIndex((block, index) =>
      switch (block.form, blockAt(doc, index).form) {
      | (Numbered(numbered), Numbered({number})) => {
          ...block,
          form: Numbered({...numbered, number}),
        }
      | _ => block
      }
    )
  settle({...doc, blocks})
}

// Marks the blocks from `from` to `to` in a callout, or out of one.
let mark = (doc: Doc.t, ~from, ~to, ~inside): Doc.t => {
  ...doc,
  blocks: doc.blocks->Array.mapWithIndex((block, index) =>
    index < from || index > to
      ? block
      : inside
      ? {...block, inCallout: true}
      : {...block, inCallout: ?None}
  ),
}

let covers = (doc: Doc.t, ~from, ~to, test) =>
  doc.blocks->Array.slice(~start=from, ~end=to + 1)->Array.some(test)

// Lifts the blocks the selection covers above the block before them. The
// selection travels with them, since ids and offsets do not change. A block
// that heads others does not move, and a block that goes on from the one
// above moves only among blocks like it: a row among the rows of its table.
// A block jumps over a whole table. At a callout's edge a block crosses it
// one step at a time: the first blocks of a callout go out above its start,
// and the blocks right after a callout go into it, in place.
let moveUp = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) =>
    let (from, to) = reach(doc, selection)
    if from == 0 || covers(doc, ~from, ~to, heads) {
      doc
    } else if covers(doc, ~from, ~to, continues) {
      continues(blockAt(doc, from - 1)) ? moveBlocks(doc, ~from, ~to, ~by=-1) : doc
    } else if tableAt(doc, from - 1) {
      moveBlocks(doc, ~from, ~to, ~by=headerOf(doc, from - 1) - from)
    } else if startAt(doc, from - 1) {
      moveBlocks(mark(doc, ~from, ~to, ~inside=false), ~from, ~to, ~by=-1)
    } else if inAt(doc, from - 1) && !covers(doc, ~from, ~to, Doc.isIn) {
      settle(mark(doc, ~from, ~to, ~inside=true))
    } else {
      moveBlocks(doc, ~from, ~to, ~by=-1)
    }
  }

// Lowers the blocks the selection covers under the block after them. The
// last blocks of a callout go out of it, in place, and the blocks right
// before a start go into its callout, under the start.
let moveDown = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) =>
    let (from, to) = reach(doc, selection)
    if covers(doc, ~from, ~to, heads) {
      doc
    } else if covers(doc, ~from, ~to, continues) {
      doc.blocks->Array.get(to + 1)->Option.mapOr(false, continues)
        ? moveBlocks(doc, ~from, ~to, ~by=1)
        : doc
    } else if doc.blocks->Array.get(to + 1)->Option.mapOr(false, Doc.isHeader) {
      moveBlocks(doc, ~from, ~to, ~by=lastRowOf(doc, to + 1) - to)
    } else if inAt(doc, to) && !inAt(doc, to + 1) {
      settle(mark(doc, ~from, ~to, ~inside=false))
    } else if to + 1 >= doc.blocks->Array.length {
      doc
    } else if startAt(doc, to + 1) {
      moveBlocks(mark(doc, ~from, ~to, ~inside=true), ~from, ~to, ~by=1)
    } else {
      moveBlocks(doc, ~from, ~to, ~by=1)
    }
  }

// Where a drag of a grip lets a block go: right before a block, or right
// after it.
type place = Above(Doc.id) | Below(Doc.id)

// The blocks a drag of the grip of `id` carries, by index: the selection's
// blocks when it covers `id`, or else the block alone. A callout's start
// carries its whole callout.
let carried = (doc: Doc.t, index) => {
  let (from, to) = switch doc.selection {
  | Some(selection) =>
    let (from, to) = reach(doc, selection)
    index >= from && index <= to ? (from, to) : (index, index)
  | None => (index, index)
  }
  (from, covers(doc, ~from, ~to, Doc.isStart) ? lastOf(doc, to, Doc.isIn) : to)
}

// Lets the blocks that `id` carries go at `place`, as a drag of its grip
// does. Above a callout's start and below it are outside the callout; beside
// any other block in a callout is inside. A callout never goes into a
// callout. Rows go only among the rows of their own table, under its header,
// and no other block goes between two rows. A drop that cannot be made, or
// that changes nothing, gives `doc` back.
let drop = (doc: Doc.t, ~id: Doc.id, ~place: place): Doc.t => {
  let target = switch place {
  | Above(target) | Below(target) => target
  }
  switch (Doc.find(doc, id), Doc.find(doc, target)) {
  | (Some(index), Some(at)) if !Doc.isHeader(blockAt(doc, index)) =>
    let (from, to) = carried(doc, index)
    let landing = switch place {
    | Above(_) => at
    | Below(_) => (startAt(doc, at) ? lastOf(doc, at, Doc.isIn) : at) + 1
    }
    let inside = switch place {
    | Below(_) if startAt(doc, at) => false
    | _ => inAt(doc, at)
    }
    let rows = covers(doc, ~from, ~to, Doc.isRow)
    let allowed = if covers(doc, ~from, ~to, Doc.isHeader) {
      false
    } else if rows {
      !covers(doc, ~from, ~to, block => !Doc.isRow(block)) &&
      tableAt(doc, at) &&
      headerOf(doc, at) == headerOf(doc, from) &&
      landing > headerOf(doc, from)
    } else {
      !(doc.blocks->Array.get(landing)->Option.mapOr(false, Doc.isRow))
    }
    let starts = doc.blocks->Array.slice(~start=from, ~end=to + 1)->Array.findIndexOpt(Doc.isStart)
    let marked = switch starts {
    | Some(first) => from + first - 1
    | None => to
    }
    let changes = covers(doc, ~from, ~to=marked, block => Doc.isIn(block) != inside)
    if !allowed || inside && starts != None || (landing > from && landing <= to) {
      doc
    } else if landing == from || landing == to + 1 {
      changes ? settle(mark(doc, ~from, ~to=marked, ~inside)) : doc
    } else {
      moveBlocks(
        mark(doc, ~from, ~to=marked, ~inside),
        ~from,
        ~to,
        ~by=landing < from ? landing - from : landing - to - 1,
      )
    }
  | _ => doc
  }
}

// The references of a text that name an atom of `source`, in order.
let refsIn = (text: Doc.text, ~source: dict<Doc.atom>) =>
  text.marks
  ->Array.toSorted((a, b) => Int.compare(a.start, b.start))
  ->Array.filter(mark =>
    switch mark.kind {
    | Ref(id) => source->Dict.has(id)
    | _ => false
    }
  )

// The references in pasted blocks that name an atom of `atoms`, one per
// reference in order. `atoms` is the document's own, or the atoms a paste
// brings along. Each is copied under an id the caller mints, so two
// references never share one atom by accident.
let adopted = (doc: Doc.t, ~blocks: array<Doc.text>, ~atoms: option<dict<Doc.atom>>=?): array<
  Doc.id,
> => {
  let source = atoms->Option.getOr(doc.atoms)
  blocks->Array.flatMap(text =>
    refsIn(text, ~source)->Array.filterMap(mark =>
      switch mark.kind {
      | Ref(id) => Some(id)
      | _ => None
      }
    )
  )
}

// Each adopted reference of a text rewritten to its copy, `fresh` in order,
// last first so offsets hold.
let renamed = (text: Doc.text, ~source, ~fresh: array<Doc.id>): Doc.text =>
  refsIn(text, ~source)
  ->Array.mapWithIndex((mark, at) => (mark, fresh->Array.getUnsafe(at)))
  ->Array.toReversed
  ->Array.reduce(text, (text, (mark, fresh)) =>
    Runs.splice(text, ~from=mark.start, ~to=mark.stop, ~inserted=Runs.reference(fresh))
  )

// The uses of the atom `old`, under the key of its copy `fresh`.
let usesCopied = (doc: Doc.t, ~old: Doc.id, ~fresh: Doc.id) =>
  doc.uses->Array.filterMap(((key, row)) =>
    key->String.startsWith(old ++ ".")
      ? Some((fresh ++ key->String.slice(~start=old->String.length), row))
      : None
  )

// Copies each atom of `source` that the pasted blocks name, one copy per
// reference under `atomIds`, with the uses of the atom it copies. The
// blocks name the copies. A reference to an atom `source` does not hold
// stays as it is.
let adopt = (doc: Doc.t, ~blocks: array<Doc.block>, ~source, ~atomIds: array<Doc.id>) => {
  let olds = adopted(doc, ~blocks=blocks->Array.map(block => block.content), ~atoms=source)
  if atomIds->Array.length != olds->Array.length {
    panic("paste takes one atom id for every reference it copies")
  }
  let copies = olds->Array.mapWithIndex((old, at) => (old, atomIds->Array.getUnsafe(at)))
  let atoms = doc.atoms->Dict.copy
  copies->Array.forEach(((old, fresh)) => atoms->Dict.set(fresh, source->Dict.getUnsafe(old)))
  let uses =
    doc.uses->Array.concat(copies->Array.flatMap(((old, fresh)) => usesCopied(doc, ~old, ~fresh)))
  let (blocks, _) = blocks->Array.reduce(([], 0), ((out, taken), block) => {
    let count = refsIn(block.content, ~source)->Array.length
    let fresh = atomIds->Array.slice(~start=taken, ~end=taken + count)
    let content = renamed(block.content, ~source, ~fresh)
    (out->Array.concat([{...block, content}]), taken + count)
  })
  ({...doc, atoms, uses}, blocks)
}

// A pasted block of prose, with no form of its own.
let loose = (content: Doc.text): Doc.block => {id: "", form: Paragraph, content}

// Whether pasted blocks are a table alone: a header and its rows.
let isGrid = (blocks: array<Doc.block>) =>
  blocks->Array.get(0)->Option.mapOr(false, Doc.isHeader) && blocks->Array.every(Doc.isTable)

// What parts the pasted blocks when a block takes them as one text: a
// newline in a code block, a space elsewhere. A code block and a callout's
// start, at a caret, take them so when they bring a form or a mark. A cell
// takes them so when they bring a form and are not a table alone, and a
// block editor when they bring a form. Any other block takes the blocks as
// they are.
let parting = (
  doc: Doc.t,
  selection: Doc.selection,
  ~into: Doc.block,
  blocks: array<Doc.block>,
) => {
  let formed = blocks->Array.length > 1 || blocks->Array.some(block => block.form != Paragraph)
  let marked = blocks->Array.some(block => block.content.marks != [])
  let loses = formed || (marked && !Behavior.marks(into.form))
  if Doc.isCode(into) && loses {
    Some("\n")
  } else if Doc.isStart(into) && collapsed(selection) && loses {
    Some(" ")
  } else if (Doc.isBlock(doc) || (Doc.isTable(into) && !isGrid(blocks))) && formed {
    Some(" ")
  } else {
    None
  }
}

// The texts of the pasted blocks as one block of prose, parted by
// `separator`. A block that holds no mark takes it as plain text.
let flatten = (blocks: array<Doc.block>, ~separator, ~into: Doc.form) => {
  let joined =
    blocks
    ->Array.slice(~start=1)
    ->Array.reduce((blocks->Array.getUnsafe(0)).content, (joined, block) =>
      Runs.concat(Runs.concat(joined, plain(separator)), block.content)
    )
  loose(Behavior.marks(into) ? joined : plain(joined.text))
}

// One block of prose pasted at a caret: its text goes in there. An empty
// paragraph takes the form the block brings.
let pasteText = (doc: Doc.t, index, ~offset, pasted: Doc.block) => {
  let here = blockAt(doc, index)
  let content = Runs.splice(here.content, ~from=offset, ~to=offset, ~inserted=pasted.content)
  let doc = settle(replace(doc, index, content))
  let doc =
    here.content.text == "" && here.form == Paragraph && pasted.form != Paragraph
      ? update(doc, index, block => {...block, form: pasted.form})
      : doc
  let offset = offset + pasted.content.text->String.length
  {...doc, selection: caret(here.id, offset, Runs.before(content, offset))}
}

// The table whose header is at `header`, with empty columns added at its
// end until it has `columns`.
let rec widened = (doc: Doc.t, header, ~columns) => {
  let count = Table.count(blockAt(doc, header).content.text)
  count < columns ? widened(addColumn(doc, header, ~at=count), header, ~columns) : doc
}

// A table pasted at a cell: its rows fill the cells from the caret's cell,
// to the right and down, its header as a plain row. Rows past the last
// take `ids` in order, and columns past the last are added. The caret lands
// at the end of the last cell pasted.
let fillCells = (doc: Doc.t, index, ~offset, ~blocks: array<Doc.block>, ~ids) => {
  let header = headerOf(doc, index)
  let left = Table.at(blockAt(doc, index).content.text, offset).index
  let grid = blocks->Array.map(block => Table.parts(block.content))
  let wide = grid->Array.reduce(0, (most, cells) => Math.Int.max(most, cells->Array.length))
  let fresh = at =>
    switch ids->Array.get(at) {
    | Some(id) => id
    | None => panic("paste takes one id for every pasted block, and one more")
    }
  let doc =
    grid->Array.reduceWithIndex(widened(doc, header, ~columns=left + wide), (doc, _, at) =>
      index + at > lastRowOf(doc, header)
        ? rowAfter(doc, index + at - 1, newRow(doc, header, ~id=fresh(at)))
        : doc
    )
  let doc = fillRows(doc, ~top=index, ~left, grid)
  let last = grid->Array.length - 1
  cellEnd(doc, blockAt(doc, index + last).id, left + grid->Array.getUnsafe(last)->Array.length - 1)
}

// A pasted block among the blocks of the document, under `id`, in the
// callout of the block it lands in unless it brings its own.
let placed = (pasted: Doc.block, ~id, ~among: Doc.block): Doc.block => {
  id,
  form: pasted.form,
  content: pasted.content,
  inCallout: ?(Doc.isIn(pasted) ? Some(true) : among.inCallout),
}

// The first block of a split paste and the pasted blocks after it. The
// first pasted block joins the text before the caret, with its form when
// that text is empty and it brings one. Before an empty text a block that
// joins nothing takes the place. Otherwise the text stays alone.
let leading = (here: Doc.block, ~head: Doc.text, blocks: array<Doc.block>) => {
  let first = blocks->Array.getUnsafe(0)
  if Behavior.joins(first.form) {
    let form = head.text == "" && first.form != Paragraph ? first.form : here.form
    let (content, _) = seamed(head, first.content)
    ({...here, form, content}, blocks->Array.slice(~start=1))
  } else if head.text == "" {
    (placed(first, ~id=here.id, ~among=here), blocks->Array.slice(~start=1))
  } else {
    ({...here, content: head}, blocks)
  }
}

// Several blocks pasted at a caret, or one that joins no text: the block
// splits there. Its id stays with the first block. The last pasted block
// joins the text after the caret, or that text stays in a paragraph of its
// own. The other new blocks take `ids` in order, that paragraph last. The
// caret lands at the end of the last pasted block.
let pasteBlocks = (doc: Doc.t, index, ~offset, ~blocks, ~ids) => {
  let here = blockAt(doc, index)
  let length = here.content.text->String.length
  let head = Runs.slice(here.content, ~from=0, ~to=offset)
  let tail = Runs.slice(here.content, ~from=offset, ~to=length)
  let (lead, rest) = leading(here, ~head, blocks)
  let fresh = at =>
    switch ids->Array.get(at) {
    | Some(id) => id
    | None => panic("paste takes one id for every pasted block, and one more")
    }
  let middle = rest->Array.mapWithIndex((pasted, at) => placed(pasted, ~id=fresh(at), ~among=here))
  let (out, last, offset) = switch middle->Array.at(-1) {
  | Some(block) if Behavior.joins(block.form) =>
    let (content, _) = seamed(block.content, tail)
    let joined = {...block, content}
    let between = middle->Array.slice(~start=0, ~end=-1)
    ([lead, ...between, joined], joined, block.content.text->String.length)
  | ending =>
    let (last, offset) = switch ending {
    | Some(block) => (block, block.content.text->String.length)
    | None => (lead, (blocks->Array.getUnsafe(0)).content.text->String.length)
    }
    let after =
      tail.text == ""
        ? []
        : [
            {
              Doc.id: fresh(rest->Array.length),
              form: Paragraph,
              content: tail,
              inCallout: ?here.inCallout,
            },
          ]
    ([lead, ...middle, ...after], last, offset)
  }
  {
    ...splice(doc, ~from=index, ~to=index + 1, out),
    selection: caret(last.id, offset, Runs.before(last.content, offset)),
  }
}

// Pastes blocks at the caret, over the selection when there is one. One
// block of prose goes into the text at the caret, and several split the
// block. A table pasted in a table fills its cells. A code block, a cell, a
// callout's start and a block editor may take the blocks as one text. New
// blocks take `ids`, one per pasted block and one more, and the copied atoms
// take `atomIds`, one per adopted reference, both minted by the caller. `atoms` holds the atoms a paste brings;
// without it, the references name the document's own.
let rec paste = (
  doc: Doc.t,
  ~blocks: array<Doc.block>,
  ~ids: array<Doc.id>,
  ~atomIds: array<Doc.id>=[],
  ~atoms: option<dict<Doc.atom>>=?,
): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(_) if blocks->Array.length == 0 => doc
  | Some(selection) if cellsOf(doc, selection) != None =>
    paste(deleteRange(doc, selection), ~blocks, ~ids, ~atomIds, ~atoms?)
  | Some(selection) =>
    let into = blockOf(doc, selection.focus.block)
    switch parting(doc, selection, ~into, blocks) {
    | Some(separator) =>
      // A block that holds no mark keeps no reference to copy.
      let atomIds = Behavior.marks(into.form) ? atomIds : []
      paste(doc, ~blocks=[flatten(blocks, ~separator, ~into=into.form)], ~ids=[], ~atomIds, ~atoms?)
    | None if !collapsed(selection) =>
      paste(deleteRange(doc, selection), ~blocks, ~ids, ~atomIds, ~atoms?)
    | None =>
      let source = atoms->Option.getOr(doc.atoms)
      let (doc, blocks) = adopt(doc, ~blocks, ~source, ~atomIds)
      let index = indexOf(doc, selection.focus.block)
      let offset = selection.focus.offset
      switch blocks {
      | [pasted] if Behavior.joins(pasted.form) => pasteText(doc, index, ~offset, pasted)
      | _ if isGrid(blocks) && tableAt(doc, index) => fillCells(doc, index, ~offset, ~blocks, ~ids)
      | _ => pasteBlocks(doc, index, ~offset, ~blocks, ~ids)
      }
    }
  }

// Sets the value of an atom. No block changes: the blocks hold references.
// The box closes when the atom it edits takes a value that is not a string.
let value = (doc: Doc.t, ~id: Doc.id, ~value: JSON.t): Doc.t =>
  switch doc.atoms->Dict.get(id) {
  | Some(atom) =>
    let atoms = doc.atoms->Dict.copy
    let atom = {...atom, value}
    atoms->Dict.set(id, atom)
    let editing = switch doc.editing {
    | Some({atom: editing}) if editing == id && Doc.textOf(atom) == None => None
    | other => other
    }
    {...doc, atoms, editing}
  | None => panic(`The atom ${id} is not in the document`)
  }

// Sets the text of an atom, its value as a string. When the atom's box is
// open, its caret lands at `offset`, the end of the text when none is
// given.
let edit = (doc: Doc.t, ~id: Doc.id, ~text: string, ~offset=?): Doc.t => {
  let doc = value(doc, ~id, ~value=String(text))
  let editing = switch doc.editing {
  | Some({atom}) if atom == id =>
    Some({Doc.atom: id, offset: offset->Option.getOr(text->String.length)})
  | other => other
  }
  {...doc, editing}
}

// Mints an atom under `id`, which the caller minted, and places its
// reference at the caret, over the selection when there is one. The caret
// lands after the atom. A block editor takes no atom.
let rec insert = (doc: Doc.t, ~id: Doc.id, ~format: string, ~value: JSON.t): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(_) if Doc.isBlock(doc) => doc
  | Some(selection) if plainHolds(doc, selection.focus) || plainHolds(doc, selection.anchor) => doc
  | Some(selection) if !collapsed(selection) =>
    insert(deleteRange(doc, selection), ~id, ~format, ~value)
  | Some({focus: {block, offset}}) =>
    let index = indexOf(doc, block)
    let reference = Runs.reference(id)
    let content = Runs.splice(
      blockAt(doc, index).content,
      ~from=offset,
      ~to=offset,
      ~inserted=reference,
    )
    let offset = offset + reference.text->String.length
    let atoms = doc.atoms->Dict.copy
    atoms->Dict.set(id, {format, value, placement: Dict.make()})
    {
      ...replace(doc, index, content),
      atoms,
      selection: caret(block, offset, Runs.placed(content, offset)),
    }
  }

// Whether a block of `was` already has `form`: a numbered item has it
// whatever its number and its box.
let has = (was: Doc.form, form: Doc.form) =>
  switch (was, form) {
  | (Numbered(_), Numbered(_)) => true
  | _ => was == form
  }

// The form a block of `was` takes for `form`. A task keeps its box when it
// is numbered, and a numbered task when it becomes an item. A numbered item
// keeps its number.
let takes = (was: Doc.form, form: Doc.form): Doc.form =>
  switch (was, form) {
  | (Numbered(_), Numbered(_)) => was
  | (Task(done), Numbered(numbered)) => Numbered({...numbered, box: Some(done)})
  | (Numbered({box: Some(done)}), Item) => Task(done)
  | _ => form
  }

// Sets the form of every block the selection covers. Setting the form a
// block already has turns it back into prose, so one key toggles. Only a
// block holding one reference alone takes the display form. A block editor
// takes no form, and a rule keeps its own.
let form = (doc: Doc.t, ~form: Doc.form): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(_) if Doc.isBlock(doc) => doc
  | Some(selection) =>
    let (from, to) = reach(doc, selection)
    let formless = (block: Doc.block) => Behavior.formless(block.form) || bare(block)
    let covered =
      doc.blocks->Array.slice(~start=from, ~end=to + 1)->Array.filter(block => !formless(block))
    let already = covered->Array.every(block => has(block.form, form))
    let blocks = doc.blocks->Array.mapWithIndex((block, index) =>
      if index < from || index > to || formless(block) {
        block
      } else if already {
        {...block, form: Paragraph}
      } else if form == Display && !Runs.soleRef(block.content) {
        block
      } else {
        {...block, form: takes(block.form, form)}
      }
    )
    settle({...doc, blocks})
  }

// Ticks the task `id`: a done task opens, and an open one is done. Any
// other block stays.
let tick = (doc: Doc.t, ~id: Doc.id): Doc.t => {
  ...doc,
  blocks: doc.blocks->Array.map(block =>
    switch block.form {
    | Task(done) if block.id == id => {...block, form: Task(!done)}
    | Numbered({box: Some(done)} as numbered) if block.id == id => {
        ...block,
        form: Numbered({...numbered, box: Some(!done)}),
      }
    | _ => block
    }
  ),
}

// Replaces the placement of an atom. No block and no text changes.
let place = (doc: Doc.t, ~id: Doc.id, ~placement: dict<JSON.t>): Doc.t =>
  switch doc.atoms->Dict.get(id) {
  | Some(atom) =>
    let atoms = doc.atoms->Dict.copy
    atoms->Dict.set(id, {...atom, placement})
    {...doc, atoms}
  | None => doc
  }

// Mints an atom under `atom` and places its reference alone in a display
// block, under the block where the selection ends. An empty paragraph
// becomes that display block; any other block stays whole, and a new one
// takes `block`. Both ids are the caller's. The atom's uses come by slot
// and are written under its key. The box closes and the caret lands after
// the atom. A block editor takes no atom.
let embed = (
  doc: Doc.t,
  ~atom: Doc.id,
  ~block: Doc.id,
  ~format: string,
  ~value: JSON.t,
  ~uses: array<Doc.use>,
): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(_) if Doc.isBlock(doc) => doc
  | Some({anchor, focus})
    if Behavior.formless(blockOf(doc, anchor.block).form) ||
    Behavior.formless(blockOf(doc, focus.block).form) => doc
  | Some(selection) =>
    let (_, stop) = ordered(doc, selection)
    let index = indexOf(doc, stop.block)
    let here = blockAt(doc, index)
    let content = Runs.reference(atom)
    let empty = here.form == Paragraph && here.content.text == ""
    let id = empty ? here.id : block
    let display = {Doc.id, form: Display, content}
    let blocks = empty
      ? doc.blocks->Array.with(index, display)
      : doc.blocks->Array.toSpliced(~start=index + 1, ~remove=0, ~insert=[display])
    let atoms = doc.atoms->Dict.copy
    atoms->Dict.set(atom, {format, value, placement: Dict.make()})
    let offset = content.text->String.length
    {
      ...doc,
      blocks,
      atoms,
      uses: doc.uses->Array.concat(uses->Array.map(((slot, row)) => (atom ++ "." ++ slot, row))),
      editing: None,
      selection: caret(id, offset, Runs.placed(content, offset)),
    }
  }

// Writes the row a use names, under its key `<atom id>.<slot>`: in its
// place when the key is held, after the other uses when it is new. No
// block changes.
let use = (doc: Doc.t, ~key: string, ~row: string): Doc.t => {
  ...doc,
  uses: switch doc.uses->Array.findIndex(((held, _)) => held == key) {
  | -1 => doc.uses->Array.concat([(key, row)])
  | at => doc.uses->Array.with(at, (key, row))
  },
}
