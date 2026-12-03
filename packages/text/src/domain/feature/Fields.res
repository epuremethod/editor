// A text parted into fields by newlines: the cells of a table's header or
// row, or the two fields of a callout's start and of a code block. The
// newline that parts two fields is a character of the text, so the caret
// is an offset like any other, and an edit keeps it.

let separator = "\n"

// How a text parts: at every newline, as the cells of a row do, or at the
// first one alone, so that the second field holds the rest, newlines and
// all, as the code of a code block does.
type parting = Every | First

// A field: its place among the fields, and the offsets it spans, `stop`
// excluded.
type field = {index: int, start: int, stop: int}

let all = (text: string, parting): array<field> => {
  let parts = switch (parting, text->String.indexOf(separator)) {
  | (Every, _) => text->String.split(separator)
  | (First, -1) => [text]
  | (First, at) => [text->String.slice(~start=0, ~end=at), text->String.slice(~start=at + 1)]
  }
  let start = ref(0)
  parts->Array.mapWithIndex((part, index) => {
    let from = start.contents
    let stop = from + part->String.length
    start := stop + 1
    {index, start: from, stop}
  })
}

let count = (text: string, parting) => all(text, parting)->Array.length

// The field at `index`, or an empty one at the start when there is none.
let nth = (text: string, parting, index): field =>
  all(text, parting)->Array.get(index)->Option.getOr({index, start: 0, stop: 0})

// The field that holds an offset. At the newline between two fields, the
// offset ends the first.
let at = (text: string, parting, offset): field =>
  all(text, parting)
  ->Array.find(field => offset >= field.start && offset <= field.stop)
  ->Option.getOr({index: 0, start: 0, stop: 0})

let isLast = (text: string, field: field) => field.stop == text->String.length

let isEmpty = (text: string, parting) => all(text, parting)->Array.every(f => f.start == f.stop)

// The text of each field.
let strings = (text: string, parting): array<string> =>
  all(text, parting)->Array.map(({start, stop}) => text->String.slice(~start, ~end=stop))

// Each field with its marks.
let texts = (content: Doc.text, parting): array<Doc.text> =>
  all(content.text, parting)->Array.map(({start, stop}) =>
    Runs.slice(content, ~from=start, ~to=stop)
  )

let joined = (fields: array<Doc.text>): Doc.text =>
  fields->Array.reduceWithIndex({Doc.text: "", marks: []}, (out, field, index) =>
    index == 0 ? field : Runs.concat(Runs.concat(out, {text: separator, marks: []}), field)
  )

// Removes the text between two offsets and keeps every newline that parts
// two fields.
let clear = (content: Doc.text, parting, ~from, ~to): Doc.text =>
  all(content.text, parting)
  ->Array.toReversed
  ->Array.reduce(content, (content, {start, stop}) => {
    let lo = Math.Int.max(start, from)
    let hi = Math.Int.min(stop, to)
    hi > lo ? Runs.splice(content, ~from=lo, ~to=hi, ~inserted={text: "", marks: []}) : content
  })
