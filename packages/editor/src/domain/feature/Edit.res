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

let replace = (doc: Doc.t, index, content: Doc.text): Doc.t => {
  let blocks = doc.blocks->Array.copy
  blocks->Array.set(index, {...blockAt(doc, index), content})
  {...doc, blocks}
}

let caret = (block: Doc.id, offset, pending): option<Doc.selection> => Some({
  anchor: {block, offset},
  focus: {block, offset},
  pending,
})

// A display holds one reference alone. A block that no longer does, after
// any edit, is prose again. A block marked in a callout with no start above
// it is an ordinary block again.
let settle = (doc: Doc.t): Doc.t => {
  let open_ = ref(false)
  {
    ...doc,
    blocks: doc.blocks->Array.map(block => {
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
    }),
  }
}

// Where the author of a callout's start ends: the newline that parts it
// from the date.
let parting = (block: Doc.block) => block.content.text->String.indexOf(Callout.separator)

let blockOf = (doc: Doc.t, id) => blockAt(doc, indexOf(doc, id))

let startHolds = (doc: Doc.t, point: Doc.point) => Doc.isStart(blockOf(doc, point.block))
let plainHolds = (doc: Doc.t, point: Doc.point) => Doc.isPlain(blockOf(doc, point.block))
let codeHolds = (doc: Doc.t, point: Doc.point) => Doc.isCode(blockOf(doc, point.block))

// Whether the block at `index` is a start, or is in a callout.
let startAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isStart)
let inAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isIn)
let plainAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isPlain)
let codeAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isCode)
let tableHolds = (doc: Doc.t, point: Doc.point) => Doc.isTable(blockOf(doc, point.block))
let tableAt = (doc: Doc.t, index) => doc.blocks->Array.get(index)->Option.mapOr(false, Doc.isTable)

// The line of a code block's text around `offset`: where it starts and
// where it ends.
let lineAround = (text: string, offset) => {
  let start = text->String.slice(~start=0, ~end=offset)->String.lastIndexOf("\n") + 1
  let stop = switch text->String.indexOfFrom("\n", offset) {
  | -1 => text->String.length
  | at => at
  }
  (start, stop)
}

let plain = (text: string): Doc.text => {text, marks: []}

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

// The caret at an offset of a row, taking the marks of its place.
let onCell = (doc: Doc.t, block: Doc.id, offset) => {
  ...doc,
  selection: caret(block, offset, Runs.placed(blockOf(doc, block).content, offset)),
}

let cellEnd = (doc: Doc.t, block: Doc.id, column) =>
  onCell(doc, block, Table.nth(blockOf(doc, block).content.text, column).stop)

let cellStart = (doc: Doc.t, block: Doc.id, column) =>
  onCell(doc, block, Table.nth(blockOf(doc, block).content.text, column).start)

// The header of the table the block at `index` is in.
let rec headerOf = (doc: Doc.t, index) =>
  index == 0 || Doc.isHeader(blockAt(doc, index)) ? index : headerOf(doc, index - 1)

// The last row of the table whose header is at `header`.
let lastRowOf = (doc: Doc.t, header) => {
  let last = ref(header)
  while doc.blocks->Array.get(last.contents + 1)->Option.mapOr(false, Doc.isRow) {
    last := last.contents + 1
  }
  last.contents
}

let dropped = (doc: Doc.t, index) => {...doc, blocks: Table.cut(doc.blocks, ~at=index)}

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
        form: Table({aligns: aligns->Table.put(~at, Doc.Natural)}),
      }
    | _ => {...block, content}
    }
  })

let removeColumn = (doc: Doc.t, header, ~at) =>
  overTable(doc, header, block => {
    let content = Table.deleteCell(block.content, ~at)
    switch block.form {
    | Table({aligns}) => {...block, content, form: Table({aligns: aligns->Table.cut(~at)})}
    | _ => {...block, content}
    }
  })

// The table as one empty paragraph, which keeps the header's id.
let tableGone = (doc: Doc.t, header) => {
  let last = lastRowOf(doc, header)
  let first = blockAt(doc, header)
  let blocks =
    doc.blocks
    ->Array.slice(~start=0, ~end=header)
    ->Array.concat([{...first, form: Paragraph, content: {text: "", marks: []}}])
    ->Array.concat(doc.blocks->Array.slice(~start=last + 1, ~end=doc.blocks->Array.length))
  {...doc, blocks, selection: caret(first.id, 0, [])}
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

let rowAfter = (doc: Doc.t, index, row: Doc.block) => {
  ...doc,
  blocks: doc.blocks->Table.put(~at=index + 1, row),
}

// An empty cell whose column is empty takes the column with it, or else
// its row when the row is empty. The header stays.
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

// Backspace at the start of a cell: nothing joins.
let backCell = (doc: Doc.t, index, ~cell: Table.cell) => {
  let here = blockAt(doc, index)
  switch cell.start == cell.stop ? emptied(doc, index, ~column=cell.column) : None {
  | Some(doc) => doc
  | None =>
    if cell.column > 0 {
      onCell(doc, here.id, cell.start - 1)
    } else if Doc.isRow(here) {
      let above = blockAt(doc, index - 1)
      onCell(doc, above.id, above.content.text->String.length)
    } else {
      doc
    }
  }
}

// Delete at the end of a cell: nothing joins.
let forwardCell = (doc: Doc.t, index, ~cell: Table.cell) => {
  let here = blockAt(doc, index)
  switch cell.start == cell.stop ? emptied(doc, index, ~column=cell.column) : None {
  | Some(doc) => doc
  | None =>
    if cell.stop < here.content.text->String.length {
      onCell(doc, here.id, cell.stop + 1)
    } else {
      switch doc.blocks->Array.get(index + 1) {
      | Some(next) if Doc.isRow(next) => onCell(doc, next.id, 0)
      | _ => doc
      }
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

let collapsed = (selection: Doc.selection) => selection.anchor == selection.focus

// A range with an end in a table: each row in it loses the text and keeps
// its cells, the other end is trimmed, the blocks between go, and nothing
// joins.
let clearRange = (doc: Doc.t, ~start: Doc.point, ~stop: Doc.point, ~from, ~to) => {
  let blocks = []
  doc.blocks->Array.forEachWithIndex((block, index) =>
    if index < from || index > to {
      blocks->Array.push(block)
    } else {
      let lo = index == from ? start.offset : 0
      let hi = index == to ? stop.offset : block.content.text->String.length
      if Doc.isTable(block) {
        blocks->Array.push({...block, content: Table.clear(block.content, ~from=lo, ~to=hi)})
      } else if Doc.isPlain(block) {
        if index == from || index == to {
          blocks->Array.push(block)
        }
      } else if index == from || index == to {
        let content = Runs.splice(block.content, ~from=lo, ~to=hi, ~inserted={text: "", marks: []})
        blocks->Array.push({...block, content})
      }
    }
  )
  settle({...doc, blocks, selection: caret(start.block, start.offset, [])})
}

// Whether a range runs over a newline of a row: the browser cannot type over
// it, since the cells are apart.
let crossesCells = (doc: Doc.t, selection: Doc.selection) =>
  !collapsed(selection) &&
  (selection.anchor.block != selection.focus.block ||
  (Doc.isTable(blockOf(doc, selection.focus.block)) && {
    let text = blockOf(doc, selection.focus.block).content.text
    Table.at(text, selection.anchor.offset).column != Table.at(text, selection.focus.offset).column
  })) &&
  (tableHolds(doc, selection.anchor) || tableHolds(doc, selection.focus))

// Removes what a selection over a range holds. Across blocks: the first
// block is trimmed, the last is trimmed, the blocks between go, and the two
// ends join. The first id survives. A range with an end in a table keeps the
// grid.
let deleteRange = (doc: Doc.t, selection: Doc.selection): Doc.t => {
  let (start, stop) = ordered(doc, selection)
  let from = indexOf(doc, start.block)
  let to = indexOf(doc, stop.block)
  let head = blockAt(doc, from)
  let last = blockAt(doc, to)
  if Doc.isTable(head) || Doc.isTable(last) {
    clearRange(doc, ~start, ~stop, ~from, ~to)
  } else if from == to && Doc.isPlain(head) {
    // Within a start or a code block the newline after the first field
    // stays.
    let text = head.content.text
    let at = parting(head)
    let kept = start.offset <= at && stop.offset > at ? Callout.separator : ""
    let content: Doc.text = {
      text: text->String.slice(~start=0, ~end=start.offset) ++
      kept ++
      text->String.slice(~start=stop.offset),
      marks: [],
    }
    {...replace(doc, from, content), selection: caret(start.block, start.offset, [])}
  } else if Doc.isCode(head) {
    // A range that starts in a code block takes what the last block keeps
    // into the code, as plain text.
    let text = head.content.text
    let kept = start.offset <= parting(head) ? Code.separator : ""
    let tail = if Doc.isCode(last) {
      last.content.text->String.slice(~start=Math.Int.max(stop.offset, parting(last) + 1))
    } else if Doc.isStart(last) {
      ""
    } else {
      last.content.text->String.slice(~start=stop.offset)
    }
    let content = plain(text->String.slice(~start=0, ~end=start.offset) ++ kept ++ tail)
    let blocks =
      doc.blocks
      ->Array.slice(~start=0, ~end=from)
      ->Array.concat([{...head, content}])
      ->Array.concat(doc.blocks->Array.slice(~start=to + 1, ~end=doc.blocks->Array.length))
    settle({...doc, blocks, selection: caret(start.block, start.offset, [])})
  } else if Doc.isCode(last) {
    // A range that ends in a code block keeps the code block, its language
    // and what follows the range. Nothing joins.
    let first = Runs.slice(head.content, ~from=0, ~to=start.offset)
    let {language} = Code.parts(last.content.text)
    let rest = last.content.text->String.slice(~start=Math.Int.max(stop.offset, parting(last) + 1))
    let blocks =
      doc.blocks
      ->Array.slice(~start=0, ~end=from)
      ->Array.concat([
        {...head, content: Doc.isStart(head) ? head.content : first},
        {...last, content: plain(language ++ Code.separator ++ rest)},
      ])
      ->Array.concat(doc.blocks->Array.slice(~start=to + 1, ~end=doc.blocks->Array.length))
    let selection = Doc.isStart(head)
      ? caret(head.id, head.content.text->String.length, [])
      : caret(start.block, start.offset, Runs.before(first, start.offset))
    settle({...doc, blocks, selection})
  } else if Doc.isStart(head) {
    // A range that starts in a start takes the start whole, and what the
    // last block keeps stays where it was.
    let content = Runs.slice(last.content, ~from=stop.offset, ~to=last.content.text->String.length)
    let blocks =
      doc.blocks
      ->Array.slice(~start=0, ~end=from)
      ->Array.concat([{...last, content}])
      ->Array.concat(doc.blocks->Array.slice(~start=to + 1, ~end=doc.blocks->Array.length))
    settle({...doc, blocks, selection: caret(last.id, 0, Runs.before(content, 0))})
  } else if from == to {
    let content = Runs.splice(
      blockAt(doc, from).content,
      ~from=start.offset,
      ~to=stop.offset,
      ~inserted={text: "", marks: []},
    )
    settle({
      ...replace(doc, from, content),
      selection: caret(start.block, start.offset, Runs.before(content, start.offset)),
    })
  } else {
    // A range that ends in a start takes the start whole.
    let first = head.content
    let tail = Doc.isStart(last)
      ? {Doc.text: "", marks: []}
      : Runs.slice(last.content, ~from=stop.offset, ~to=last.content.text->String.length)
    let content = Runs.concat(Runs.slice(first, ~from=0, ~to=start.offset), tail)
    let blocks =
      doc.blocks
      ->Array.slice(~start=0, ~end=from)
      ->Array.concat([{...head, content}])
      ->Array.concat(doc.blocks->Array.slice(~start=to + 1, ~end=doc.blocks->Array.length))
    settle({
      ...doc,
      blocks,
      selection: caret(start.block, start.offset, Runs.before(content, start.offset)),
    })
  }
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
  let blocks =
    doc.blocks
    ->Array.slice(~start=0, ~end=index - 1)
    ->Array.concat([{...previous, content}])
    ->Array.concat(doc.blocks->Array.slice(~start=index + 1, ~end=doc.blocks->Array.length))
  settle({...doc, blocks, selection: caret(previous.id, offset, Runs.before(content, offset))})
}

// Backspace. Over a range it removes the range. At the start of a block it
// joins the block with the previous one. After an atom it selects the atom,
// so nothing invisible is ever removed. Elsewhere it removes the character
// before the caret.
// Whether a backspace gives back the text typed before a shortcut: nothing
// has changed since the shortcut made the document.
let undoes = (doc: Doc.t) =>
  switch doc.shortcut {
  | Some({made}) =>
    made.blocks == doc.blocks && made.atoms == doc.atoms && made.selection == doc.selection
  | None => false
  }

let deleteBackward = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | _ if undoes(doc) =>
    switch doc.shortcut {
    | Some({typed}) => typed
    | None => doc
    }
  | None => doc
  | Some(selection) if !collapsed(selection) => deleteRange(doc, selection)
  | Some({focus: {block, offset}}) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    let afterStart = offset == 0 && startAt(doc, index - 1)
    switch Runs.refEnding(here.content, offset) {
    | _ if Doc.isTable(here) && offset == Table.at(here.content.text, offset).start =>
      backCell(doc, index, ~cell=Table.at(here.content.text, offset))
    | _ if Doc.isCode(here) && offset == 0 =>
      // An empty code block with no language is a paragraph again.
      if here.content.text == Code.separator {
        let blocks = doc.blocks->Array.copy
        blocks->Array.set(index, {...here, form: Paragraph, content: plain("")})
        {...doc, blocks, selection: caret(block, 0, [])}
      } else {
        doc
      }
    | _ if Doc.isStart(here) && offset == 0 => doc
    | _ if Doc.isPlain(here) && offset == parting(here) + 1 => caretOn(doc, block, parting(here))
    | _ if offset == 0 && here.form == Paragraph && (codeAt(doc, index - 1) || tableAt(doc, index - 1)) =>
      // After a code block or a table nothing joins: the caret goes to its
      // end, and an empty paragraph goes.
      let code = blockAt(doc, index - 1)
      let doc = caretOn(doc, code.id, code.content.text->String.length)
      here.content.text == ""
        ? {...doc, blocks: doc.blocks->Array.filter(other => other.id != block)}
        : doc
    | _ if afterStart && Doc.isIn(here) && here.content.text == "" && !inAt(doc, index + 1) =>
      // The only block of a callout, empty: the callout goes, and the block
      // stays as an empty paragraph.
      let blocks =
        doc.blocks
        ->Array.slice(~start=0, ~end=index - 1)
        ->Array.concat([{...here, form: Paragraph, inCallout: ?None}])
        ->Array.concat(doc.blocks->Array.slice(~start=index + 1, ~end=doc.blocks->Array.length))
      {...doc, blocks, selection: caret(block, 0, [])}
    | _ if afterStart && (here.form == Paragraph || here.form == Display) =>
      let start = blockAt(doc, index - 1)
      caretOn(doc, start.id, start.content.text->String.length)
    | Some(mark) => selectMark(doc, block, mark)
    | None =>
      if offset == 0 && here.form != Paragraph && here.form != Display {
        // A heading or an item turns back into prose before it joins. A
        // display joins at once, and its atom lands inline.
        let blocks = doc.blocks->Array.copy
        blocks->Array.set(index, {...here, form: Paragraph})
        {...doc, blocks}
      } else if offset == 0 {
        index == 0 ? doc : join(doc, index, ~side=Second)
      } else {
        let content = blockAt(doc, index).content
        let from = Runs.back(content.text, offset)
        let content = Runs.splice(content, ~from, ~to=offset, ~inserted={text: "", marks: []})
        settle({
          ...replace(doc, index, content),
          selection: caret(block, from, Runs.before(content, from)),
        })
      }
    }
  }

// Delete. Over a range it removes the range. At the end of a block it joins
// the next block onto it. Before an atom it selects the atom. Elsewhere it
// removes the character after the caret.
let deleteForward = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) if !collapsed(selection) => deleteRange(doc, selection)
  | Some({focus: {block, offset}}) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    let content = here.content
    let atEnd = offset == content.text->String.length
    switch Runs.refStarting(content, offset) {
    | _ if Doc.isTable(here) && offset == Table.at(content.text, offset).stop =>
      forwardCell(doc, index, ~cell=Table.at(content.text, offset))
    | _ if Doc.isPlain(here) && (offset == parting(here) || atEnd) => doc
    | _ if atEnd && (plainAt(doc, index + 1) || tableAt(doc, index + 1)) => doc
    | Some(mark) => selectMark(doc, block, mark)
    | None =>
      if offset == content.text->String.length {
        index + 1 < doc.blocks->Array.length ? join(doc, index + 1, ~side=First) : doc
      } else {
        let to = Runs.forward(content.text, offset)
        let content = Runs.splice(content, ~from=offset, ~to, ~inserted={text: "", marks: []})
        settle({
          ...replace(doc, index, content),
          selection: caret(block, offset, Runs.before(content, offset)),
        })
      }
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

// The forms of the two halves of a split. Prose splits into prose. A
// heading follows its text: the half that holds it stays a heading, and an
// empty half is prose. An item splits into two items, so a list goes on. A
// task splits into two tasks, and the new one is open: the second half, or
// the first when only it is empty. A display follows its atom, and the
// other half is prose.
let halves = (form: Doc.form, ~firstEmpty, ~secondEmpty): (Doc.form, Doc.form) =>
  switch form {
  | Paragraph => (Paragraph, Paragraph)
  | Item => (Item, Item)
  | Task(_) => firstEmpty && !secondEmpty ? (Task(false), form) : (form, Task(false))
  | Heading(_) | Display => firstEmpty && !secondEmpty ? (Paragraph, form) : (form, Paragraph)
  | Callout(_) | Code(_) | Table(_) | Row => (form, Paragraph)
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

// Tab in a code block: from the language to the start of the code. In the
// code, two spaces at the caret, or at the start of each line a range
// touches.
let tabCode = (doc: Doc.t, selection: Doc.selection) => {
  let index = indexOf(doc, selection.focus.block)
  let here = blockAt(doc, index)
  let at = parting(here)
  let lo = Math.Int.min(selection.anchor.offset, selection.focus.offset)
  let hi = Math.Int.max(selection.anchor.offset, selection.focus.offset)
  if lo <= at {
    collapsed(selection) ? caretOn(doc, here.id, at + 1) : doc
  } else if collapsed(selection) {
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

// Shift-Tab in a code block: from the start of the code back to the end of
// the language. In the code, up to two spaces go from the start of each
// line the selection touches.
let shiftTabCode = (doc: Doc.t, selection: Doc.selection) => {
  let index = indexOf(doc, selection.focus.block)
  let here = blockAt(doc, index)
  let at = parting(here)
  let lo = Math.Int.min(selection.anchor.offset, selection.focus.offset)
  let hi = Math.Int.max(selection.anchor.offset, selection.focus.offset)
  if collapsed(selection) && lo == at + 1 {
    caretOn(doc, here.id, at)
  } else if lo <= at {
    doc
  } else {
    reindent(doc, index, ~lo, ~hi, ~cut=start => spacesAt(here.content.text, start), ~put="")
  }
}

// Tab in a table: to the end of the next cell in the row, and in the last
// cell a new column, with the caret in its cell.
let tabCell = (doc: Doc.t, index, ~cell: Table.cell) => {
  let here = blockAt(doc, index)
  if cell.column + 1 < Table.count(here.content.text) {
    cellEnd(doc, here.id, cell.column + 1)
  } else {
    let doc = addColumn(doc, headerOf(doc, index), ~at=cell.column + 1)
    cellStart(doc, here.id, cell.column + 1)
  }
}

// Tab in a callout's start: from the author to the end of the date, and
// from the date to the start of the callout's first block, which is made,
// under `id`, when the callout has none. In a code block it indents. In a
// table it goes along the row. Anywhere else it changes nothing.
let tab = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | Some({focus: {block, offset}} as selection) if collapsed(selection) && tableHolds(doc, {block, offset}) =>
    let index = indexOf(doc, block)
    tabCell(doc, index, ~cell=Table.at(blockAt(doc, index).content.text, offset))
  | Some({anchor, focus} as selection) if anchor.block == focus.block && codeHolds(doc, focus) =>
    tabCode(doc, selection)
  | Some({focus: {block, offset}} as selection)
    if collapsed(selection) && startHolds(doc, {block, offset}) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    if offset <= parting(here) {
      caretOn(doc, block, here.content.text->String.length)
    } else if inAt(doc, index + 1) {
      caretOn(doc, blockAt(doc, index + 1).id, 0)
    } else {
      let blocks =
        doc.blocks
        ->Array.slice(~start=0, ~end=index + 1)
        ->Array.concat([{Doc.id, form: Paragraph, content: {text: "", marks: []}, inCallout: true}])
        ->Array.concat(doc.blocks->Array.slice(~start=index + 1, ~end=doc.blocks->Array.length))
      {...doc, blocks, selection: caret(id, 0, [])}
    }
  | _ => doc
  }

// Shift-Tab: from the date back to the end of the author, from a block of
// a callout back to the end of its date, and in a table to the cell before
// in the row. Anywhere else it changes nothing.
let shiftTab = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | Some({focus: {block, offset}} as selection) if collapsed(selection) && tableHolds(doc, {block, offset}) =>
    let {column} = Table.at(blockOf(doc, block).content.text, offset)
    column > 0 ? cellEnd(doc, block, column - 1) : doc
  | Some({anchor, focus} as selection) if anchor.block == focus.block && codeHolds(doc, focus) =>
    shiftTabCode(doc, selection)
  | Some({focus: {block, offset}} as selection) if collapsed(selection) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    if Doc.isStart(here) {
      offset > parting(here) ? caretOn(doc, block, parting(here)) : doc
    } else {
      switch startOf(doc, index) {
      | Some(at) =>
        let start = blockAt(doc, at)
        caretOn(doc, start.id, start.content.text->String.length)
      | None => doc
      }
    }
  | _ => doc
  }

// The kind of the callout whose start is `id`.
let kind = (doc: Doc.t, ~id: Doc.id, ~kind: string): Doc.t => {
  let index = indexOf(doc, id)
  let here = blockAt(doc, index)
  switch here.form {
  | Callout(callout) =>
    let blocks = doc.blocks->Array.copy
    blocks->Array.set(index, {...here, form: Callout({...callout, kind})})
    {...doc, blocks}
  | _ => doc
  }
}

// A paragraph under the block at `index`, under `id`, in the callout the
// block is in, with the caret.
let paragraphAfter = (doc: Doc.t, index, ~id: Doc.id) => {
  let here = blockAt(doc, index)
  let blocks =
    doc.blocks
    ->Array.slice(~start=0, ~end=index + 1)
    ->Array.concat([{Doc.id, form: Paragraph, content: plain(""), inCallout: ?here.inCallout}])
    ->Array.concat(doc.blocks->Array.slice(~start=index + 1, ~end=doc.blocks->Array.length))
  {...doc, blocks, selection: caret(id, 0, [])}
}

// Enter in a code block. In the language it goes to the start of the code.
// In the code it makes a new line with the spaces of the line it leaves.
// On a last line that holds nothing but spaces, after another line, the
// line goes and a paragraph under the block takes `id`, unless `stays`.
let newline = (doc: Doc.t, index, ~offset, ~id: Doc.id, ~stays=false) => {
  let here = blockAt(doc, index)
  let text = here.content.text
  let at = parting(here)
  if offset <= at {
    caretOn(doc, here.id, at + 1)
  } else {
    let (start, stop) = lineAround(text, offset)
    let line = text->String.slice(~start, ~end=stop)
    if !stays && stop == text->String.length && start > at + 1 && line->String.trim == "" {
      paragraphAfter(
        replace(doc, index, plain(text->String.slice(~start=0, ~end=start - 1))),
        index,
        ~id,
      )
    } else {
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
}

// Cmd-Enter in a code block or a table: a paragraph under it, under `id`,
// from any line or cell. Anywhere else it changes nothing.
let below = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | Some({focus}) if codeHolds(doc, focus) => paragraphAfter(doc, indexOf(doc, focus.block), ~id)
  | Some({focus}) if tableHolds(doc, focus) =>
    paragraphAfter(doc, lastRowOf(doc, headerOf(doc, indexOf(doc, focus.block))), ~id)
  | _ => doc
  }

// Enter in a table: to the end of the cell below. In the last row a new row,
// with the caret in its first cell. An empty last row goes, and a paragraph
// under the table takes `id`.
let enterCell = (doc: Doc.t, index, ~cell: Table.cell, ~id: Doc.id) => {
  let here = blockAt(doc, index)
  let header = headerOf(doc, index)
  if index < lastRowOf(doc, header) {
    cellEnd(doc, blockAt(doc, index + 1).id, cell.column)
  } else if Doc.isRow(here) && Table.isEmpty(here.content) {
    paragraphAfter(dropped(doc, index), index - 1, ~id)
  } else {
    {...rowAfter(doc, index, newRow(doc, header, ~id)), selection: caret(id, 0, [])}
  }
}

// Splits the block holding the caret. The first half keeps its id; the second
// takes `id`, which the caller minted. The spaces at the seam go. Over a
// range, the range goes first. Enter on an empty item or task leaves the
// list: it turns into prose and nothing splits. In a code block it makes a
// new line. In a table it goes down a column, and a range there keeps its text.
let rec split = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) if !collapsed(selection) && tableHolds(doc, Pair.second(ordered(doc, selection))) =>
    let (_, stop) = ordered(doc, selection)
    split({...doc, selection: Some({anchor: stop, focus: stop, pending: []})}, ~id)
  | Some(selection) if !collapsed(selection) => split(deleteRange(doc, selection), ~id)
  | Some({focus: {block, offset}}) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    let content = here.content
    if Doc.isTable(here) {
      enterCell(doc, index, ~cell=Table.at(content.text, offset), ~id)
    } else if Doc.isCode(here) {
      newline(doc, index, ~offset, ~id)
    } else if Doc.isStart(here) {
      tab(doc, ~id)
    } else if Doc.isListed(here.form) && content.text == "" {
      let blocks = doc.blocks->Array.copy
      blocks->Array.set(index, {...here, form: Paragraph})
      {...doc, blocks}
    } else if (
      Doc.isIn(here) &&
      !inAt(doc, index + 1) &&
      (content.text == "" || (offset == 0 && inAt(doc, index - 1)))
    ) {
      // An empty last block leaves its callout, and so does a last block
      // from its start when another block stays in the callout.
      let blocks = doc.blocks->Array.copy
      blocks->Array.set(index, {...here, inCallout: ?None})
      {...doc, blocks}
    } else {
      let first = Runs.slice(content, ~from=0, ~to=trailingBlank(content.text, offset))
      let second = Runs.slice(
        content,
        ~from=leadingBlank(content.text, offset),
        ~to=content.text->String.length,
      )
      let (firstForm, secondForm) = halves(
        here.form,
        ~firstEmpty=first.text == "",
        ~secondEmpty=second.text == "",
      )
      let blocks =
        doc.blocks
        ->Array.slice(~start=0, ~end=index)
        ->Array.concat([
          {...here, form: firstForm, content: first},
          {...here, id, form: secondForm, content: second},
        ])
        ->Array.concat(doc.blocks->Array.slice(~start=index + 1, ~end=doc.blocks->Array.length))
      settle({...doc, blocks, selection: caret(id, 0, [])})
    }
  }

let commonPrefix = (a: string, b: string, ~max) => {
  let n = ref(0)
  let limit = Math.Int.min(max, Math.Int.min(a->String.length, b->String.length))
  while n.contents < limit && a->String.charAt(n.contents) == b->String.charAt(n.contents) {
    n := n.contents + 1
  }
  n.contents
}

let commonSuffix = (a: string, b: string, ~max) => {
  let n = ref(0)
  let la = a->String.length
  let lb = b->String.length
  let limit = Math.Int.min(max, Math.Int.min(la, lb))
  while (
    n.contents < limit &&
      a->String.charAt(la - 1 - n.contents) == b->String.charAt(lb - 1 - n.contents)
  ) {
    n := n.contents + 1
  }
  n.contents
}

// The browser's input event: the block holding the focus, as the browser
// left it. `text` is the block's whole plain text and `anchor` and `focus`
// the selection inside it. The model diffs the old text against the new one
// to find the span that changed, so marks move with it. Composition, dead
// keys and autocorrect all land here. The diff stays inside the reach of the
// old selection and of the new one, so a letter typed beside its twin lands
// where the caret was, and a backspace beside its twin removes the letter
// before the caret. Inserted text takes the pending marks; text that
// replaces a selection takes the marks of the selection's first character.
let input = (doc: Doc.t, ~text: string, ~anchor: int, ~focus: int): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) =>
    let id = selection.focus.block
    let index = indexOf(doc, id)
    let old = blockAt(doc, index).content
    let (lo, hi) =
      selection.anchor.block == id
        ? (
            Math.Int.min(selection.anchor.offset, selection.focus.offset),
            Math.Int.max(selection.anchor.offset, selection.focus.offset),
          )
        : (selection.focus.offset, selection.focus.offset)
    let oldLength = old.text->String.length
    let newLength = text->String.length
    let prefix = commonPrefix(old.text, text, ~max=Math.Int.min(lo, Math.Int.min(anchor, focus)))
    let suffix = commonSuffix(
      old.text,
      text,
      ~max=Math.Int.min(
        Math.Int.min(oldLength - hi, newLength - Math.Int.max(anchor, focus)),
        Math.Int.min(oldLength, newLength) - prefix,
      ),
    )
    let from = prefix
    let to = oldLength - suffix
    let inserted = text->String.slice(~start=prefix, ~end=newLength - suffix)
    // Typed text is never a reference: what replaces a selected atom is text.
    // A callout's start and a code block hold no mark.
    let kinds = Doc.isPlain(blockAt(doc, index))
      ? []
      : (to > from ? Runs.at(old, from) : selection.pending)->Array.filter(k => !Runs.isRef(k))
    // Punctuation typed at the end of a run lands outside it, and so does
    // a space typed at the end of a code span: what is typed then drops the
    // marks that end at the caret, and the caret keeps what it took.
    let ending =
      old.marks
      ->Array.filter(mark => mark.stop == from && mark.start < from)
      ->Array.map(mark => mark.kind)
    let outside = to == from && Runs.punctuation(inserted, ~spaces=Runs.has(ending, Code)) > 0
    let kinds = outside ? kinds->Array.filter(kind => !Runs.has(ending, kind)) : kinds
    let content = Runs.splice(
      old,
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
    | Some((from, to)) if !Doc.isPlain(block) =>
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
      | Some((from, to)) if !Doc.isPlain(block) => Runs.covered(block.content, ~from, ~to, kind)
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

let isLink = (kind: Doc.kind) =>
  switch kind {
  | Link(_) => true
  | _ => false
  }

// Wraps the selection in a link to `href`, in place of any link it held.
// On a caret the link becomes pending.
let link = (doc: Doc.t, ~href: string): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) if collapsed(selection) && plainHolds(doc, selection.focus) => doc
  | Some(selection) if collapsed(selection) =>
    let pending = Runs.sorted(
      selection.pending->Array.filter(kind => !isLink(kind))->Array.concat([Link(href)]),
    )
    {...doc, selection: Some({...selection, pending})}
  | Some(selection) =>
    overSelection(doc, selection, (content, ~from, ~to) => {
      let marks = content.marks->Array.flatMap(mark =>
        if !isLink(mark.kind) || mark.stop <= from || mark.start >= to {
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

// Places the selection where a click or a drag put it. A caret takes the
// marks of its place, and never sits inside an atom: it steps out of a
// reference, forward unless told otherwise. A range holds no pending marks.
// A selection placed in the blocks closes the box.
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
  {...doc, selection: Some({anchor, focus, pending}), editing: None}
}

let placeAt = (doc: Doc.t, point: Doc.point, ~forward=true) =>
  select(doc, ~anchor=point, ~focus=point, ~forward)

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

// The same place in a cell of another row.
let sameSpot = (doc: Doc.t, target: Doc.block, ~cell: Table.cell, ~offset) => {
  let other = Table.nth(target.content.text, cell.column)
  onCell(doc, target.id, Math.Int.min(other.start + offset - cell.start, other.stop))
}

// Up in a table: the same place in the cell above, and from the header the
// end of the block before.
let up = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | Some({focus: {block, offset} as focus}) if tableHolds(doc, focus) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    if Doc.isRow(here) {
      sameSpot(doc, blockAt(doc, index - 1), ~cell=Table.at(here.content.text, offset), ~offset)
    } else if index > 0 {
      let above = blockAt(doc, index - 1)
      onCell(doc, above.id, above.content.text->String.length)
    } else {
      doc
    }
  | _ => doc
  }

// Down in a table: the same place in the cell below, and from the last row
// the start of the block after.
let down = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | Some({focus: {block, offset} as focus}) if tableHolds(doc, focus) =>
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    switch doc.blocks->Array.get(index + 1) {
    | Some(next) if Doc.isRow(next) =>
      sameSpot(doc, next, ~cell=Table.at(here.content.text, offset), ~offset)
    | Some(next) => onCell(doc, next.id, 0)
    | None => doc
    }
  | _ => doc
  }

// The row and the column that hold the selection's focus, in a table.
let inTable = (doc: Doc.t) =>
  switch doc.selection {
  | Some({focus: {block, offset} as focus}) if tableHolds(doc, focus) =>
    let index = indexOf(doc, block)
    Some((index, Table.at(blockAt(doc, index).content.text, offset).column))
  | _ => None
  }

// An empty row under the caret's, with the caret in its column.
let rowBelow = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch inTable(doc) {
  | Some((index, column)) =>
    cellStart(rowAfter(doc, index, newRow(doc, headerOf(doc, index), ~id)), id, column)
  | None => doc
  }

// Shift-Enter: in a table an empty row under the caret's, with the caret
// in its first cell. In a code block a new line, and the caret stays in the
// code. Anywhere else it changes nothing. Over a range the range goes first.
let rec lineBreak = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | Some(selection) if !collapsed(selection) && codeHolds(doc, selection.focus) =>
    lineBreak(deleteRange(doc, selection), ~id)
  | Some({focus}) if codeHolds(doc, focus) =>
    newline(doc, indexOf(doc, focus.block), ~offset=focus.offset, ~id, ~stays=true)
  | _ =>
    switch inTable(doc) {
    | Some((index, _)) =>
      cellStart(rowAfter(doc, index, newRow(doc, headerOf(doc, index), ~id)), id, 0)
    | None => doc
    }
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
      cellEnd(removeColumn(doc, header, ~at=column), here.id, column + 1 < count ? column : column - 1)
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

// The first and last block a selection covers, by index.
let reach = (doc: Doc.t, selection: Doc.selection) => {
  let (start, stop) = ordered(doc, selection)
  (indexOf(doc, start.block), indexOf(doc, stop.block))
}

let moveBlocks = (doc: Doc.t, ~from, ~to, ~by): Doc.t => {
  let moved = doc.blocks->Array.slice(~start=from, ~end=to + 1)
  let rest =
    doc.blocks
    ->Array.slice(~start=0, ~end=from)
    ->Array.concat(doc.blocks->Array.slice(~start=to + 1, ~end=doc.blocks->Array.length))
  let at = from + by
  let blocks =
    rest
    ->Array.slice(~start=0, ~end=at)
    ->Array.concat(moved)
    ->Array.concat(rest->Array.slice(~start=at, ~end=rest->Array.length))
  {...doc, blocks}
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
// selection travels with them, since ids and offsets do not change. At a
// callout's edge a block crosses it one step at a time: the first blocks
// of a callout go out above its start, and the blocks right after a
// callout go into it, in place. A start does not move. A row moves among
// the rows of its table, and a block jumps over a whole table.
let moveUp = (doc: Doc.t): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(selection) =>
    let (from, to) = reach(doc, selection)
    if from == 0 || covers(doc, ~from, ~to, Doc.isStart) || covers(doc, ~from, ~to, Doc.isHeader) {
      doc
    } else if covers(doc, ~from, ~to, Doc.isRow) {
      Doc.isRow(blockAt(doc, from - 1)) ? moveBlocks(doc, ~from, ~to, ~by=-1) : doc
    } else if tableAt(doc, from - 1) {
      moveBlocks(doc, ~from, ~to, ~by=headerOf(doc, from - 1) - from)
    } else if startAt(doc, from - 1) {
      settle(moveBlocks(mark(doc, ~from, ~to, ~inside=false), ~from, ~to, ~by=-1))
    } else if inAt(doc, from - 1) && !covers(doc, ~from, ~to, Doc.isIn) {
      mark(doc, ~from, ~to, ~inside=true)
    } else {
      settle(moveBlocks(doc, ~from, ~to, ~by=-1))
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
    if covers(doc, ~from, ~to, Doc.isStart) || covers(doc, ~from, ~to, Doc.isHeader) {
      doc
    } else if covers(doc, ~from, ~to, Doc.isRow) {
      doc.blocks->Array.get(to + 1)->Option.mapOr(false, Doc.isRow)
        ? moveBlocks(doc, ~from, ~to, ~by=1)
        : doc
    } else if doc.blocks->Array.get(to + 1)->Option.mapOr(false, Doc.isHeader) {
      moveBlocks(doc, ~from, ~to, ~by=lastRowOf(doc, to + 1) - to)
    } else if inAt(doc, to) && !inAt(doc, to + 1) {
      mark(doc, ~from, ~to, ~inside=false)
    } else if to + 1 >= doc.blocks->Array.length {
      doc
    } else if startAt(doc, to + 1) {
      settle(moveBlocks(mark(doc, ~from, ~to, ~inside=true), ~from, ~to, ~by=1))
    } else {
      settle(moveBlocks(doc, ~from, ~to, ~by=1))
    }
  }

// The references in pasted blocks that name an atom of `atoms`, one per
// reference in order. `atoms` is the document's own, or the atoms a paste
// brings along. Each is copied under an id the caller mints, so two
// references never share one atom by accident.
let adopted = (
  doc: Doc.t,
  ~blocks: array<Doc.text>,
  ~atoms: option<dict<Doc.atom>>=?,
): array<Doc.id> => {
  let source = atoms->Option.getOr(doc.atoms)
  blocks->Array.flatMap(text =>
    text.marks
    ->Array.toSorted((a, b) => Int.compare(a.start, b.start))
    ->Array.filterMap(mark =>
      switch mark.kind {
      | Ref(id) if source->Dict.has(id) => Some(id)
      | _ => None
      }
    )
  )
}

// Rewrites each adopted reference to its copy, last first so offsets hold.
let renamed = (text: Doc.text, ~take: Doc.id => option<Doc.id>): Doc.text => {
  let refs =
    text.marks
    ->Array.filter(mark => Runs.isRef(mark.kind))
    ->Array.toSorted((a, b) => Int.compare(a.start, b.start))
  let renames = refs->Array.filterMap(mark =>
    switch mark.kind {
    | Ref(id) => take(id)->Option.map(fresh => (mark, fresh))
    | _ => None
    }
  )
  renames
  ->Array.toReversed
  ->Array.reduce(text, (text, (mark, fresh)) => {
    let reference = "{{" ++ fresh ++ "}}"
    Runs.splice(
      text,
      ~from=mark.start,
      ~to=mark.stop,
      ~inserted={
        text: reference,
        marks: [{kind: Ref(fresh), start: 0, stop: reference->String.length}],
      },
    )
  })
}

// A pasted block of prose, with no form of its own.
let loose = (content: Doc.text): Doc.block => {id: "", form: Paragraph, content}

// Whether a pasted block of this form joins the text around the caret. A
// code block, a table, a callout's start and a display stand alone.
let joins = (form: Doc.form) =>
  switch form {
  | Paragraph | Heading(_) | Item | Task(_) => true
  | _ => false
  }

// Pastes blocks at the caret, over the selection when there is one. One
// block of prose goes into the text at the caret. Several split the block:
// the first pasted block joins the text before the caret, the last joins
// the text after, both the way a join does, and the rest sit between as new
// blocks. A pasted block keeps its form. The first takes the form of the
// block it joins, unless no text stands before the caret and it brings a
// form of its own. A code block, a table and a display join nothing: the
// text around them stays in blocks of its own. New blocks take `ids`, one
// per pasted block and one more, and the copied atoms take `atomIds`, one
// per adopted reference, both minted by the caller. `atoms` holds the atoms
// a paste brings; without it, the references name the document's own. A
// copied atom takes the uses of the atom it copies, under its own key. A
// reference to an atom neither holds stays as it is. The caret lands at the
// end of what was pasted. A block editor, a cell and a callout's start take
// the blocks as one text, parted by spaces, and a code block by newlines.
let rec paste = (
  doc: Doc.t,
  ~blocks: array<Doc.block>,
  ~ids: array<Doc.id>,
  ~atomIds: array<Doc.id>=[],
  ~atoms: option<dict<Doc.atom>>=?,
): Doc.t => {
  let count = blocks->Array.length
  let texts = blocks->Array.map(block => block.content)
  let formed =
    count > 1 || blocks->Array.some(block => block.form != Paragraph)
  let flat = (separator, ~marked) => {
    let joined =
      texts
      ->Array.slice(~start=1)
      ->Array.reduce(texts->Array.getUnsafe(0), (joined, text) =>
        Runs.concat(Runs.concat(joined, plain(separator)), text)
      )
    [loose(marked ? joined : plain(joined.text))]
  }
  switch doc.selection {
  | None => doc
  | _ if count == 0 => doc
  | Some({focus}) if codeHolds(doc, focus) && (formed || texts->Array.some(text => text.marks != [])) =>
    paste(doc, ~blocks=flat("\n", ~marked=false), ~ids=[], ~atomIds=[])
  | Some({focus} as selection)
    if collapsed(selection) &&
    startHolds(doc, focus) &&
    (formed || texts->Array.some(text => text.marks != [])) =>
    paste(doc, ~blocks=flat(" ", ~marked=false), ~ids=[], ~atomIds=[])
  | Some({focus}) if (Doc.isBlock(doc) || tableHolds(doc, focus)) && formed =>
    paste(doc, ~blocks=flat(" ", ~marked=true), ~ids=[], ~atomIds, ~atoms?)
  | Some(selection) if !collapsed(selection) =>
    paste(deleteRange(doc, selection), ~blocks, ~ids, ~atomIds, ~atoms?)
  | Some({focus: {block, offset}}) =>
    let source = atoms->Option.getOr(doc.atoms)
    let olds = adopted(doc, ~blocks=texts, ~atoms=source)
    if atomIds->Array.length != olds->Array.length {
      panic("paste takes one atom id for every reference it copies")
    }
    let kept = doc.atoms->Dict.copy
    let uses = doc.uses->Array.copy
    let next = ref(0)
    let take = old =>
      switch source->Dict.get(old) {
      | Some(atom) =>
        let fresh = atomIds->Array.getUnsafe(next.contents)
        next := next.contents + 1
        kept->Dict.set(fresh, atom)
        let prefix = old ++ "."
        doc.uses->Array.forEach(((key, row)) =>
          if key->String.startsWith(prefix) {
            uses->Array.push((fresh ++ key->String.slice(~start=old->String.length), row))
          }
        )
        Some(fresh)
      | None => None
      }
    let blocks =
      blocks->Array.map(pasted => {...pasted, content: renamed(pasted.content, ~take)})
    let doc = {...doc, atoms: kept, uses}
    let index = indexOf(doc, block)
    let here = blockAt(doc, index)
    let content = here.content
    let first = blocks->Array.getUnsafe(0)
    if count == 1 && joins(first.form) {
      let takes = content.text == "" && here.form == Paragraph && first.form != Paragraph
      let content = Runs.splice(content, ~from=offset, ~to=offset, ~inserted=first.content)
      let offset = offset + first.content.text->String.length
      let doc = replace(doc, index, content)
      let doc = takes
        ? {
            ...doc,
            blocks: doc.blocks->Array.mapWithIndex((block, at) =>
              at == index ? {...block, form: first.form} : block
            ),
          }
        : doc
      {...doc, selection: caret(block, offset, Runs.before(content, offset))}
    } else {
      let minted = ref(0)
      let fresh = () =>
        switch ids->Array.get(minted.contents) {
        | Some(id) =>
          minted := minted.contents + 1
          id
        | None => panic("paste takes one id for every pasted block, and one more")
        }
      let head = Runs.slice(content, ~from=0, ~to=offset)
      let tail = Runs.slice(content, ~from=offset, ~to=content.text->String.length)
      let placed = (pasted: Doc.block, ~id, ~content): Doc.block => {
        id,
        form: pasted.form,
        content,
        inCallout: ?(Doc.isIn(pasted) ? Some(true) : here.inCallout),
      }
      let out = []
      // The block that keeps the id of the one the caret was in.
      let rest = if joins(first.form) {
        let form = head.text == "" && first.form != Paragraph ? first.form : here.form
        let (joined, _) = seamed(head, first.content)
        out->Array.push({...here, form, content: joined})
        blocks->Array.slice(~start=1)
      } else if head.text == "" {
        out->Array.push(placed(first, ~id=here.id, ~content=first.content))
        blocks->Array.slice(~start=1)
      } else {
        out->Array.push({...here, content: head})
        blocks
      }
      let last = rest->Array.length - 1
      let end = ref((here.id, (out->Array.getUnsafe(0)).content, first.content.text->String.length))
      rest->Array.forEachWithIndex((pasted, at) => {
        let id = fresh()
        if at == last && joins(pasted.form) {
          let (joined, _) = seamed(pasted.content, tail)
          out->Array.push(placed(pasted, ~id, ~content=joined))
          end := (id, joined, pasted.content.text->String.length)
        } else {
          out->Array.push(placed(pasted, ~id, ~content=pasted.content))
          end := (id, pasted.content, pasted.content.text->String.length)
        }
      })
      let lastJoins = switch rest->Array.at(-1) {
      | Some(pasted) => joins(pasted.form)
      | None => false
      }
      if !lastJoins && tail.text != "" {
        out->Array.push({
          id: fresh(),
          form: Paragraph,
          content: tail,
          inCallout: ?here.inCallout,
        })
      }
      let (lastId, lastContent, offset) = end.contents
      let blocks =
        doc.blocks
        ->Array.slice(~start=0, ~end=index)
        ->Array.concat(out)
        ->Array.concat(doc.blocks->Array.slice(~start=index + 1, ~end=doc.blocks->Array.length))
      settle({
        ...doc,
        blocks,
        selection: caret(lastId, offset, Runs.before(lastContent, offset)),
      })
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
    let reference = "{{" ++ id ++ "}}"
    let content = Runs.splice(
      blockAt(doc, index).content,
      ~from=offset,
      ~to=offset,
      ~inserted={
        text: reference,
        marks: [{kind: Ref(id), start: 0, stop: reference->String.length}],
      },
    )
    let offset = offset + reference->String.length
    let atoms = doc.atoms->Dict.copy
    atoms->Dict.set(id, {format, value, placement: Dict.make()})
    {
      ...replace(doc, index, content),
      atoms,
      selection: caret(block, offset, Runs.placed(content, offset)),
    }
  }

// Sets the form of every block the selection covers. Setting the form a
// block already has turns it back into prose, so one key toggles. Only a
// block holding one reference alone takes the display form. A block editor
// takes no form.
let form = (doc: Doc.t, ~form: Doc.form): Doc.t =>
  switch doc.selection {
  | None => doc
  | Some(_) if Doc.isBlock(doc) => doc
  | Some(selection) =>
    let (from, to) = reach(doc, selection)
    let formless = (block: Doc.block) => Doc.isPlain(block) || Doc.isTable(block)
    let covered =
      doc.blocks->Array.slice(~start=from, ~end=to + 1)->Array.filter(block => !formless(block))
    let already = covered->Array.every(block => block.form == form)
    let blocks = doc.blocks->Array.mapWithIndex((block, index) =>
      if index < from || index > to || formless(block) {
        block
      } else if already {
        {...block, form: Paragraph}
      } else if form == Display && !Runs.soleRef(block.content) {
        block
      } else {
        {...block, form}
      }
    )
    {...doc, blocks}
  }

// Ticks the task `id`: a done task opens, and an open one is done. Any
// other block stays.
let tick = (doc: Doc.t, ~id: Doc.id): Doc.t => {
  ...doc,
  blocks: doc.blocks->Array.map(block =>
    switch block.form {
    | Task(done) if block.id == id => {...block, form: Task(!done)}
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
  | Some(selection) if plainHolds(doc, selection.focus) || plainHolds(doc, selection.anchor) => doc
  | Some(selection) if tableHolds(doc, selection.focus) || tableHolds(doc, selection.anchor) => doc
  | Some(selection) =>
    let (_, stop) = ordered(doc, selection)
    let index = indexOf(doc, stop.block)
    let here = blockAt(doc, index)
    let reference = "{{" ++ atom ++ "}}"
    let content: Doc.text = {
      text: reference,
      marks: [{kind: Ref(atom), start: 0, stop: reference->String.length}],
    }
    let empty = here.form == Paragraph && here.content.text == ""
    let id = empty ? here.id : block
    let display = {Doc.id, form: Display, content}
    let blocks = empty
      ? doc.blocks->Array.map(other => other.id == id ? display : other)
      : doc.blocks
        ->Array.slice(~start=0, ~end=index + 1)
        ->Array.concat([display])
        ->Array.concat(doc.blocks->Array.slice(~start=index + 1, ~end=doc.blocks->Array.length))
    let atoms = doc.atoms->Dict.copy
    atoms->Dict.set(atom, {format, value, placement: Dict.make()})
    let offset = reference->String.length
    {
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
