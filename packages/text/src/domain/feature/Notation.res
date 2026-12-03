// The notation a scenario writes a document in, and the one it is read back
// out as. One line is one block. The text of the line is the block's text
// in inline markdown, `|` is the caret and `{` `}` hold a selection. A line
// may start with `@a ` to name the block's id; a line that names none gets
// a letter by position. A backslash keeps the character after it literal.
// A callout opens with its start line, `::: note "Anna" 2026-11-07`, holds
// the lines after it, and closes with `:::` alone, which is no block. A
// code block is its fence: the opening line with the language, one line
// for each line of the code, and the closing fence. A code line reads no
// mark. A line that ends in a lone backslash goes on in the next line, as
// in markdown: the block's text holds a new line there. A line that starts
// with `¦` is a row of a table: `¦` closes each cell, one space stands on
// each side of its text, and a header's bars take
// `=`, with a colon on the side the column aligns to. Selected cells hold
// `«` right after the bar of their first cell and `»` right before the bar
// that closes their last.

type read = {doc: Doc.t, labeled: bool}

let letters = "abcdefghijklmnopqrstuvwxyz"

// The id a block gets from its position: `a` to `z`, then `aa`, `ab` and on.
let rec letter = index =>
  (index >= 26 ? letter(index / 26 - 1) : "") ++ letters->String.charAt(mod(index, 26))

let labelLine = /^@([a-z][a-z0-9]*)(?: |$)/

let raise = (line, message) => panic(`Notation, line ${Int.toString(line)}: ${message}`)

// The delimiters of inline markdown, kept literal when a line is plain. A
// double brace is kept too: the browser hands a reference back as its
// characters, and the mark comes from the block it edits.
let quote = (text: string) =>
  text
  ->String.replaceRegExp(/[*_`\[\]]/g, "\\$&")
  ->String.replaceRegExp(/\{\{/g, "\\{\\{")
  ->String.replaceRegExp(/\}\}/g, "\\}\\}")

// The text of a callout's start or a code block with its markers taken
// out. A backslash keeps a marker, a backslash or an `@` literal.
let fieldMarkers = (raw: string): Inline.read => {
  let markers: array<Inline.found> = []
  let out = ref("")
  let length = raw->String.length
  let index = ref(0)
  while index.contents < length {
    let c = raw->String.charAt(index.contents)
    let next = raw->String.charAt(index.contents + 1)
    if c == "\\" && ["|", "{", "}", "\\", "@"]->Array.includes(next) {
      out := out.contents ++ next
      index := index.contents + 2
    } else if ["|", "{", "}"]->Array.includes(c) {
      let marker: Inline.marker = switch c {
      | "|" => Caret
      | "{" => Open
      | _ => Close
      }
      markers->Array.push({marker, offset: out.contents->String.length, kinds: []})
      index := index.contents + 1
    } else {
      out := out.contents ++ c
      index := index.contents + 1
    }
  }
  {text: {text: out.contents, marks: []}, markers}
}

let labelOf = (raw: string) =>
  switch labelLine->RegExp.exec(raw) {
  | Some(found) =>
    let name = found->RegExp.Result.matches->Array.getUnsafe(0)->Option.getOr("")
    let whole = found->RegExp.Result.fullMatch
    (Some(name), raw->String.slice(~start=whole->String.length))
  | None => (None, raw)
  }

// A line of the source, or the lines of one code block gathered: its
// fence, and its text with the markers still in.
type entry = Line(string) | Fenced({label: option<string>, fence: string, text: string})

let cellBar = "¦"

// The cells of a row, each as written, with a backslash kept off a literal
// bar. A last empty part is what follows the closing bar.
let rowParts = (rest: string) => {
  let out = []
  let cell = ref("")
  let index = ref(cellBar->String.length)
  let length = rest->String.length
  while index.contents < length {
    let c = rest->String.charAt(index.contents)
    if c == "\\" && rest->String.charAt(index.contents + 1) == cellBar {
      cell := cell.contents ++ cellBar
      index := index.contents + 2
    } else if c == cellBar {
      out->Array.push(cell.contents)
      cell := ""
      index := index.contents + 1
    } else {
      cell := cell.contents ++ c
      index := index.contents + 1
    }
  }
  out
}

let headMark = /^(:?)=(:?)/

let cellOpen = "«"
let cellClose = "»"

let padded = (cell: string) => {
  let cell = cell->String.startsWith(" ") ? cell->String.slice(~start=1) : cell
  cell->String.endsWith(" ") ? cell->String.slice(~start=0, ~end=-1) : cell
}

// A row read into its form, its text and its markers, the markers counted
// over the row's whole text, and whether it holds a corner of selected
// cells. A first corner opens at the start of its cell and a last one
// closes at its end.
let readRow = (rest: string): (Doc.form, Doc.text, array<Inline.found>, bool) => {
  let parts = rowParts(rest)
  let header = parts->Array.get(0)->Option.mapOr(false, part => headMark->RegExp.test(part))
  let aligns = []
  let bodies = parts->Array.map(part =>
    switch header ? headMark->RegExp.exec(part) : None {
    | Some(found) =>
      aligns->Array.push(Table.aligned(found))
      part->String.slice(~start=found->RegExp.Result.fullMatch->String.length)
    | None => part
    }
  )
  let out = ref(({text: "", marks: []}: Doc.text))
  let markers: array<Inline.found> = []
  let cornered = ref(false)
  let corner = (marker: Inline.marker) => {
    cornered := true
    markers->Array.push({marker, offset: out.contents.text->String.length, kinds: []})
  }
  bodies->Array.forEachWithIndex((body, index) => {
    if index > 0 {
      out := Runs.concat(out.contents, {text: Fields.separator, marks: []})
    }
    let opens = body->String.startsWith(cellOpen)
    let body = opens ? body->String.slice(~start=1) : body
    let closes = body->String.endsWith(cellClose)
    let body = closes ? body->String.slice(~start=0, ~end=-1) : body
    if opens {
      corner(Open)
    }
    let {text, markers: found} = Inline.read(padded(body))
    let by = out.contents.text->String.length
    found->Array.forEach(one => markers->Array.push({...one, offset: one.offset + by}))
    out := Runs.concat(out.contents, text)
    if closes {
      corner(Close)
    }
  })
  (header ? Table({aligns: aligns}) : Row, out.contents, markers, cornered.contents)
}

// A rule, with the markers of the selection after its dashes.
let ruled = /^---[|{}]*$/

let readLine = (entry, ~plain, ~block) =>
  switch entry {
  | Fenced({label, fence, text}) =>
    let {text, markers} = fieldMarkers(text)
    (label, Doc.Code({fence: fence}), text, markers, false)
  | Line(raw) if !plain && !block && labelOf(raw)->Pair.second->String.startsWith(cellBar) =>
    let (label, rest) = labelOf(raw)
    let (form, text, markers, cornered) = readRow(rest)
    (label, form, text, markers, cornered)
  | Line(raw) if !plain && !block && ruled->RegExp.test(labelOf(raw)->Pair.second) =>
    let (label, rest) = labelOf(raw)
    let {text, markers} = Inline.read(rest->String.slice(~start=Form.rule->String.length))
    (label, Doc.Rule, text, markers, false)
  | Line(raw) =>
    let (label, rest) = labelOf(raw)
    let (form, text) = plain || block ? (Doc.Paragraph, rest) : Form.read(rest)
    // A backslash keeps a number and a dot at the start of a paragraph as
    // text: no markdown escape keeps a digit.
    let text =
      !plain && form == Paragraph && /^\\\d/->RegExp.test(text)
        ? text->String.slice(~start=1)
        : text
    let {text, markers} = switch form {
    | Callout(_) => fieldMarkers(text)
    | _ => Inline.read(plain ? quote(text) : text, ~references=!block)
    }
    (label, form, text, markers, false)
  }

// The source's lines, with the lines of each code block gathered into one
// entry, the lines a backslash goes on with joined by a new line, and the
// line each entry starts on.
let entries = (all: array<string>, ~fences, ~breaks) => {
  let out = []
  let index = ref(0)
  let count = all->Array.length
  while index.contents < count {
    let raw = all->Array.getUnsafe(index.contents)
    let line = index.contents + 1
    let (label, rest) = labelOf(raw)
    switch fences ? Code.opens(rest) : None {
    | Some((fence, language)) =>
      let lines = []
      let closed = ref(false)
      index := index.contents + 1
      while !closed.contents && index.contents < count {
        let next = all->Array.getUnsafe(index.contents)
        if Code.closes(next, ~fence) {
          closed := true
        } else {
          lines->Array.push(next)
        }
        index := index.contents + 1
      }
      if !closed.contents {
        raise(line, "a code block with no closing fence")
      }
      let text = language ++ Fields.separator ++ lines->Array.join("\n")
      out->Array.push((Fenced({label, fence, text}), line))
    | None =>
      let joined = ref(raw)
      index := index.contents + 1
      while breaks && Inline.breaks(joined.contents) && index.contents < count {
        joined :=
          joined.contents->String.slice(~start=0, ~end=-1) ++
          "\n" ++
          all->Array.getUnsafe(index.contents)
        index := index.contents + 1
      }
      out->Array.push((Line(joined.contents), line))
    }
  }
  out
}

// Reads a document. A plain source holds no marks: its delimiters are text,
// the way the browser hands a block back. A block editor reads no form and
// no reference.
let read = (source: string, ~plain=false, ~block as oneBlock=false): read => {
  let lines = source->String.endsWith("\n") ? source->String.slice(~start=0, ~end=-1) : source
  let anchor = ref(None)
  let focus = ref(None)
  let pending = ref([])
  let cells = ref(false)
  let labeled = ref(false)
  let open_ = ref(false)
  let count = ref(0)
  let above = ref(None)
  let callouts = !plain && !oneBlock
  let all = lines->String.split("\n")
  let blockOf = (entry, line) => {
    let (label, form, content, markers, cornered) = readLine(entry, ~plain, ~block=oneBlock)
    cells := cells.contents || cornered
    let inCallout = switch form {
    | Callout(_) =>
      if open_.contents {
        raise(line, "a callout inside a callout")
      }
      open_ := true
      false
    | _ => open_.contents
    }
    let id = switch label {
    | Some(name) =>
      labeled := true
      name
    | None => letter(count.contents)
    }
    count := count.contents + 1
    let made = {Doc.id, form, content, inCallout: ?(inCallout ? Some(true) : None)}
    switch (Numbering.after(above.contents, made), form) {
    | (Some(next), Numbered({number})) if number != next =>
      raise(line, `the number ${Int.toString(number)} where the list holds ${Int.toString(next)}`)
    | _ => ()
    }
    above := Some(made)
    markers->Array.forEach(({marker, offset, kinds}) =>
      switch marker {
      | Caret =>
        if anchor.contents != None {
          raise(line, "a caret when the document already holds a selection")
        }
        anchor := Some({Doc.block: id, offset})
        focus := Some({Doc.block: id, offset})
        pending := kinds
      | Open =>
        if anchor.contents != None {
          raise(line, "a second { when the document already holds a selection")
        }
        anchor := Some({Doc.block: id, offset})
      | Close =>
        if anchor.contents == None {
          raise(line, "a } before any {")
        }
        if focus.contents != None {
          raise(line, "a second }")
        }
        focus := Some({Doc.block: id, offset})
      }
    )
    made
  }
  let blocks =
    entries(all, ~fences=callouts, ~breaks=!plain)->Array.filterMap(((entry, line)) =>
      switch entry {
      | Line(":::") if callouts =>
        if !open_.contents {
          raise(line, "a ::: with no callout open")
        }
        open_ := false
        None
      | _ => Some(blockOf(entry, line))
      }
    )
  if open_.contents {
    raise(all->Array.length, "a callout with no :::")
  }
  let selection = switch (anchor.contents, focus.contents) {
  | (Some(anchor), Some(focus)) =>
    Some({Doc.anchor, focus, pending: pending.contents, cells: ?(cells.contents ? Some(true) : None)})
  | (Some(_), None) => raise(lines->String.split("\n")->Array.length, "a { without its }")
  | _ => None
  }
  let seen = Set.make()
  blocks->Array.forEachWithIndex((block, index) => {
    if seen->Set.has(block.id) {
      raise(index + 1, `the id ${block.id} is used twice`)
    }
    seen->Set.add(block.id)
  })
  {
    doc: {
      blocks,
      selection,
      atoms: Dict.make(),
      uses: [],
      editing: None,
      block: ?(oneBlock ? Some(true) : None),
    },
    labeled: labeled.contents,
  }
}

// The markers a block writes: its caret, or the end of the selection it
// holds. A selection over several blocks opens in one and closes in another.
let points = (doc: Doc.t, block: Doc.block): array<Inline.point> =>
  switch doc.selection {
  | None => []
  | Some({anchor, focus, pending}) if anchor == focus =>
    anchor.block == block.id ? [{marker: Caret, offset: anchor.offset, kinds: pending}] : []
  | Some(selection) =>
    let (start, stop) = Edit.ordered(doc, selection)
    let out = []
    if start.block == block.id {
      out->Array.push({Inline.marker: Open, offset: start.offset, kinds: []})
    }
    if stop.block == block.id {
      out->Array.push({Inline.marker: Close, offset: stop.offset, kinds: []})
    }
    out
  }

// A field of a callout's start with its markers in, at offsets counted
// from `from`.
let field = (text: string, ~from: int, ~points: array<Inline.point>) => {
  let escaped = c => ["|", "{", "}", "\\"]->Array.includes(c) ? "\\" ++ c : c
  let at = offset =>
    points
    ->Array.filter(point => point.offset == from + offset)
    ->Array.map(point =>
      switch point.marker {
      | Caret => "|"
      | Open => "{"
      | Close => "}"
      }
    )
    ->Array.join("")
  let out = ref("")
  for index in 0 to text->String.length - 1 {
    out := out.contents ++ at(index) ++ escaped(text->String.charAt(index))
  }
  out.contents ++ at(text->String.length)
}

let startLine = (doc: Doc.t, block: Doc.block, callout: Doc.callout) => {
  let {author, date} = Callout.parts(block.content.text)
  let points = points(doc, block)
  Callout.write(
    callout,
    ~author=field(Callout.quote(author), ~from=0, ~points),
    ~date=field(date, ~from=author->String.length + 1, ~points),
  )
}

// A code block as its fence: the language and each line of the code with
// their markers in, and a line that starts with `@` behind a backslash.
let fenced = (doc: Doc.t, block: Doc.block, {fence}: Doc.code) => {
  let {code} = Code.parts(block.content.text)
  let fence = Code.fenceFor(fence, code)
  let lines = field(block.content.text, ~from=0, ~points=points(doc, block))->String.split("\n")
  let language = lines->Array.getUnsafe(0)
  let code =
    lines
    ->Array.slice(~start=1)
    ->Array.map(line => line->String.startsWith("@") ? "\\" ++ line : line)
  [fence ++ language]->Array.concat(code)->Array.concat([fence])->Array.join("\n")
}

let alignMark = (align: Doc.align) =>
  switch align {
  | Natural => "="
  | Left => ":="
  | Right => "=:"
  | Center => ":=:"
  }

// The two ends of selected cells in document order.
let corners = (doc: Doc.t) =>
  doc.selection->Option.flatMap(selection =>
    Edit.cellsOf(doc, selection)->Option.map(_ => Edit.ordered(doc, selection))
  )

// A row as its cells, each with the markers it holds. Selected cells write
// their corners and no other marker.
let written = (doc: Doc.t, block: Doc.block) => {
  let corners = corners(doc)
  let points = corners == None ? points(doc, block) : []
  let corner = (point: Doc.point, index) =>
    point.block == block.id && Table.at(block.content.text, point.offset).index == index
  let marks = switch block.form {
  | Table({aligns}) => aligns->Array.map(alignMark)
  | _ => []
  }
  let cells =
    Table.cells(block.content.text)
    ->Array.mapWithIndex(({start, stop}, index) => {
      let held =
        points
        ->Array.filter(point => point.offset >= start && point.offset <= stop)
        ->Array.map(point => {...point, offset: point.offset - start})
      let body =
        Inline.write(Runs.slice(block.content, ~from=start, ~to=stop), ~points=held)
        ->String.replaceAll(cellBar, "\\" ++ cellBar)
      let (opens, closes) = switch corners {
      | Some((start, stop)) => (corner(start, index), corner(stop, index))
      | None => (false, false)
      }
      let mark = marks->Array.get(index)->Option.getOr("")
      `${cellBar}${mark}${opens ? cellOpen : ""} ${body} ${closes ? cellClose : ""}`
    })
    ->Array.join("")
  cells ++ cellBar
}

// A line of prose with a backslash before each new line. A bare backslash
// before a new line or at the end takes a second one, so that it stays
// text.
let broken = (line: string) => {
  let kept = out => Inline.breaks(out) ? out ++ "\\" : out
  line
  ->String.split("\n")
  ->Array.reduceWithIndex("", (out, part, index) =>
    index == 0 ? part : kept(out) ++ "\\\n" ++ part
  )
  ->kept
}

let write = (doc: Doc.t, ~labels=false): string => {
  let lone = Doc.isBlock(doc)
  doc.blocks
  ->Array.mapWithIndex((block, index) => {
    let text = switch block.form {
    | Callout(callout) if !lone => startLine(doc, block, callout)
    | Code(code) if !lone => fenced(doc, block, code)
    | Table(_) | Row if !lone => written(doc, block)
    | _ =>
      let inline = Inline.write(block.content, ~points=points(doc, block), ~references=!lone)
      // A bar at the start of a paragraph is the caret: the notation
      // escapes a bar of the text already.
      let line =
        lone || (block.form == Paragraph && inline->String.startsWith("|"))
          ? inline
          : Form.write(block.form, inline, ~notation=true)
      broken(line)
    }
    let text = text->String.startsWith("@") ? "\\" ++ text : text
    let text = labels ? `@${block.id} ${text}` : text
    let closes =
      !lone &&
      (Doc.isStart(block) || Doc.isIn(block)) &&
      !(doc.blocks->Array.get(index + 1)->Option.mapOr(false, Doc.isIn))
    closes ? text ++ "\n:::" : text
  })
  ->Array.join("\n")
}
