// How a block of each form takes the edits. An edit asks these answers and
// not the form, so what a form does under editing is said here once. A block
// of prose holds marks, splits and joins. A block with fields parts its text
// into fields, keeps its form, and joins no block by Backspace or Delete: a
// form key and an embed leave it be.

// What Enter does in a block with fields.
type enter =
  // It goes on as Tab does.
  | Tabs
  // It makes a new line in the last field, and goes on as Tab does before it.
  | Lines
  // It goes down a column, and adds a row at the end.
  | Down

// Where Tab puts the caret in the next field.
type lands = AtStart | AtEnd

// What Tab does in the last field.
type last =
  // It goes into the callout, into a block made for it when it has none.
  | Opens
  // It indents the lines, and Shift-Tab takes the indent off.
  | Indents
  // It adds a column after it, and goes there.
  | Widens
  // It goes to the first field of the block below, or adds a block like it
  // under the last, as Enter does. Shift-Tab from the first field goes to the
  // end of the block above.
  | Wraps

// What Backspace and Delete do with an empty field.
type empty =
  // Nothing of their own.
  | Stays
  // Backspace at the start of a block whose fields are all empty makes it a
  // paragraph.
  | Unforms
  // An empty cell takes its column with it when the column is empty, or
  // else its row when the row is empty. The header stays, and the only
  // column takes the table with it and leaves an empty paragraph.
  | Shrinks

// What a delete over a range across blocks does with the block at one of
// its ends.
type range =
  // Where the two ends join, the range takes the block whole. A range that
  // starts in it leaves the last block with its own id.
  | Whole
  // At the last end the block joins only a block like it, with what its
  // last field holds after the range. Under any other block it stays, with
  // its first field, and nothing joins.
  | Plain
  // Each row in the range loses its text and keeps its cells, and nothing
  // joins.
  | Grid

// How a block with fields stands among the blocks around it.
type place =
  | Alone
  // It heads the blocks after it, and does not move.
  | Heads
  // It goes on from the block above, as a row goes on from its table: the
  // caret crosses between them as between two cells, and it moves only
  // among blocks like it.
  | Continues

type fields = {
  parting: Fields.parting,
  marks: bool,
  place: place,
  enter: enter,
  lands: lands,
  last: last,
  empty: empty,
  // Whether Delete at the end of a field goes on into the next field.
  // Backspace at the start of a field always goes back into the one before.
  onward: bool,
  range: range,
}

// The forms of the two halves of a split.
type halves =
  // Both keep the form.
  | Both
  // Both keep the form, and the new one is an open task.
  | Open
  // The half that holds the text keeps the form, and the other is prose.
  | Follows

type prose = {
  // Whether Backspace at its start turns it into a paragraph before it
  // joins.
  unforms: bool,
  halves: halves,
  // Whether a pasted block of this form joins the text around the caret.
  joins: bool,
  // Whether a selection holds it whole: an end that lands in it goes to its
  // far edge, and a caret beside it selects it with Up or Down.
  whole: bool,
  // Whether Shift-Enter makes a new line in its text.
  breaks: bool,
}

type t = Prose(prose) | Fields(fields)

let header = {
  parting: Every,
  marks: true,
  place: Heads,
  enter: Down,
  lands: AtEnd,
  last: Widens,
  empty: Shrinks,
  onward: true,
  range: Grid,
}

let ofForm = (form: Doc.form): t =>
  switch form {
  | Paragraph => Prose({unforms: false, halves: Both, joins: true, whole: false, breaks: true})
  | Heading(_) | Footnote(_) =>
    Prose({unforms: true, halves: Follows, joins: true, whole: false, breaks: false})
  | Item => Prose({unforms: true, halves: Both, joins: true, whole: false, breaks: true})
  | Task(_) | Numbered({box: Some(_)}) =>
    Prose({unforms: true, halves: Open, joins: true, whole: false, breaks: true})
  | Numbered({box: None}) =>
    Prose({unforms: true, halves: Both, joins: true, whole: false, breaks: true})
  | Display | Rule =>
    Prose({unforms: false, halves: Follows, joins: false, whole: true, breaks: false})
  | Callout(_) =>
    Fields({
      parting: First,
      marks: false,
      place: Heads,
      enter: Tabs,
      lands: AtEnd,
      last: Opens,
      empty: Stays,
      onward: false,
      range: Whole,
    })
  | Code(_) =>
    Fields({
      parting: First,
      marks: false,
      place: Alone,
      enter: Lines,
      lands: AtStart,
      last: Indents,
      empty: Unforms,
      onward: false,
      range: Plain,
    })
  | Table(_) => Fields(header)
  | Row => Fields({...header, place: Continues, last: Wraps})
  }

let fields = (form: Doc.form) =>
  switch ofForm(form) {
  | Fields(fields) => Some(fields)
  | Prose(_) => None
  }

let marks = (form: Doc.form) => fields(form)->Option.mapOr(true, fields => fields.marks)

let formless = (form: Doc.form) => fields(form) != None

let joins = (form: Doc.form) =>
  switch ofForm(form) {
  | Prose({joins}) => joins
  | Fields(_) => false
  }

let whole = (form: Doc.form) =>
  switch ofForm(form) {
  | Prose({whole}) => whole
  | Fields(_) => false
  }

let breaks = (form: Doc.form) =>
  switch ofForm(form) {
  | Prose({breaks}) => breaks
  | Fields(_) => false
  }

// The forms of the two halves when a block of `form` splits. `moved` says
// the first half is empty and the second holds the text.
let halves = (form: Doc.form, ~moved): (Doc.form, Doc.form) =>
  switch ofForm(form) {
  | Prose({halves: Both}) => (form, form)
  | Prose({halves: Open}) =>
    let opened = switch form {
    | Numbered(numbered) => Doc.Numbered({...numbered, box: Some(false)})
    | _ => Task(false)
    }
    moved ? (opened, form) : (form, opened)
  | Prose({halves: Follows}) => moved ? (Paragraph, form) : (form, Paragraph)
  | Fields(_) => (form, Paragraph)
  }
