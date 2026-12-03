// A table's cells, in the model and on the port. In the model the text of a
// header or a row is its cells, its fields parted at every newline, so the
// caret is an offset like any other. On the port a table is a GitHub table:
// the header is one row of two lines, its titles and its delimiter, and each
// body row is one line.

type cell = Fields.field

let cells = (text: string): array<cell> => Fields.all(text, Every)

let count = (text: string) => Fields.count(text, Every)

let nth = (text: string, column: int): cell => Fields.nth(text, Every, column)

let at = (text: string, offset: int): cell => Fields.at(text, Every, offset)

let parts = (content: Doc.text): array<Doc.text> => Fields.texts(content, Every)

let empty = (columns: int): Doc.text => {
  text: Fields.separator->String.repeat(Math.Int.max(0, columns - 1)),
  marks: [],
}

let isEmpty = (content: Doc.text) => Fields.isEmpty(content.text, Every)

let insertCell = (content: Doc.text, ~at): Doc.text =>
  Fields.joined(
    parts(content)->Array.toSpliced(~start=at, ~remove=0, ~insert=[{text: "", marks: []}]),
  )

let deleteCell = (content: Doc.text, ~at): Doc.text =>
  Fields.joined(parts(content)->Array.toSpliced(~start=at, ~remove=1, ~insert=[]))

// The cells from column `at` on take `cells`, one each. A cell past the
// last column is lost.
let fill = (content: Doc.text, ~at, cells: array<Doc.text>): Doc.text =>
  Fields.joined(
    parts(content)->Array.mapWithIndex((cell, index) =>
      cells->Array.get(index - at)->Option.getOr(cell)
    ),
  )

// The cells from column `left` to column `right`, both included.
let span = (content: Doc.text, ~left, ~right): Doc.text =>
  Fields.joined(parts(content)->Array.slice(~start=left, ~end=right + 1))

// The titles of a line that starts with a bar, cut at each bar outside a
// code span, and whether a last bar closes the line.
let titles = (content: Doc.text): option<(array<Doc.text>, bool)> =>
  if !(content.text->String.startsWith("|")) {
    None
  } else {
    let text = content.text
    let length = text->String.length
    let bars = []
    for index in 0 to length - 1 {
      if text->String.charAt(index) == "|" && !Runs.has(Runs.at(content, index), Code) {
        bars->Array.push(index)
      }
    }
    let spans = bars->Array.mapWithIndex((bar, index) => (
      bar + 1,
      bars->Array.get(index + 1)->Option.getOr(length),
    ))
    let blank = ((from, to)) => text->String.slice(~start=from, ~end=to)->String.trim == ""
    let closed = bars->Array.length >= 2 && spans->Array.at(-1)->Option.mapOr(false, blank)
    let spans = closed ? spans->Array.slice(~start=0, ~end=-1) : spans
    let title = ((from, to)) => {
      let part = text->String.slice(~start=from, ~end=to)
      let lead = part->String.length - part->String.trimStart->String.length
      Runs.slice(content, ~from=from + lead, ~to=from + lead + part->String.trim->String.length)
    }
    Some((spans->Array.map(title), closed))
  }

// The cells of a port line, without their spaces. A bar behind a backslash
// is a bar in its cell, in a code span too.
let split = (line: string): array<string> => {
  let source = line->String.trim
  let body = source->String.startsWith("|") ? source->String.slice(~start=1) : source
  let length = body->String.length
  let out = []
  let cell = ref("")
  let index = ref(0)
  while index.contents < length {
    let c = body->String.charAt(index.contents)
    if c == "\\" && body->String.charAt(index.contents + 1) == "|" {
      cell := cell.contents ++ "|"
      index := index.contents + 2
    } else if c == "|" {
      out->Array.push(cell.contents)
      cell := ""
      index := index.contents + 1
    } else {
      cell := cell.contents ++ c
      index := index.contents + 1
    }
  }
  if cell.contents->String.trim != "" {
    out->Array.push(cell.contents)
  }
  out->Array.map(String.trim)
}

let delimiter = /^(:?)-+(:?)$/

// The alignment of a match whose two groups hold a colon or nothing: the
// colon on the left, then the one on the right.
let aligned = (found: RegExp.Result.t): Doc.align => {
  let side = n =>
    found->RegExp.Result.matches->Array.get(n)->Option.flatMap(x => x)->Option.getOr("")
  switch (side(0) == ":", side(1) == ":") {
  | (true, true) => Doc.Center
  | (true, false) => Left
  | (false, true) => Right
  | (false, false) => Natural
  }
}

let alignOf = (cell: string): option<Doc.align> => delimiter->RegExp.exec(cell)->Option.map(aligned)

// A row of two lines read into its form and the line of its titles.
let read = (row: string): option<(Doc.form, string)> =>
  switch row->String.split("\n") {
  | [titles, second] if titles->String.startsWith("|") =>
    let wanted = split(titles)->Array.length
    let aligns = split(second)->Array.filterMap(alignOf)
    wanted > 0 && aligns->Array.length == wanted && split(second)->Array.length == wanted
      ? Some((Doc.Table({aligns: aligns}), titles))
      : None
  | _ => None
  }

let isRow = (line: string) => line->String.startsWith("|")

// A port line read into a row of `columns` cells: a short row takes empty
// cells, and a long row loses what is past the header's number.
let content = (line: string, ~columns: int): Doc.text => {
  let cells = split(line)
  Fields.joined(
    Array.fromInitializer(~length=columns, index =>
      Inline.read(cells->Array.get(index)->Option.getOr(""), ~notation=false).text
    ),
  )
}

let line = (content: Doc.text) =>
  "| " ++
  parts(content)
  ->Array.map(cell => Inline.write(cell, ~notation=false)->String.replaceAll("|", "\\|"))
  ->Array.join(" | ") ++ " |"

let delimiterOf = (align: Doc.align) =>
  switch align {
  | Natural => "---"
  | Left => ":---"
  | Right => "---:"
  | Center => ":---:"
  }

// The row of a header or a body row, from the model's text.
let write = (form: Doc.form, content: Doc.text) =>
  switch form {
  | Table({aligns}) =>
    line(content) ++ "\n| " ++ aligns->Array.map(delimiterOf)->Array.join(" | ") ++ " |"
  | _ => line(content)
  }
