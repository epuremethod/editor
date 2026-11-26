// The document the editor edits: a list of blocks and one selection. Every
// edit is a pure function from one document to the next.

type id = string

// What a mark is: bold, italic, a code span, a link to an href, or a
// reference to an atom by its id. A reference's text is the id between
// double braces, so offsets count it like any characters.
type kind = Bold | Italic | Code | Link(string) | Ref(string)

// A mark spans plain-text offsets of its block, `stop` excluded. Offsets
// count the units of the string, the same units the browser counts.
type mark = {kind: kind, start: int, stop: int}

type text = {text: string, marks: array<mark>}

// The start of a callout: the word that names its kind, and what follows
// its date, kept as written: a source in angle brackets, a name after a
// hash, `annexe`.
type callout = {kind: string, rest: string}

// A code block: the opening fence as written, three or more backticks or
// tildes.
type code = {fence: string}

// How a column of a table lines up.
type align = Natural | Left | Right | Center

// The header of a table: one alignment for each column.
type table = {aligns: array<align>}

// An item of a numbered list: the number it shows, and its box when it is
// a task, done when true. The first item of a list holds any number, and
// each item under it holds the number before plus one.
type numbered = {number: int, box: option<bool>}

// The form of a block: prose, a heading with its level, an item of a
// list, a task, which is an item with a box, done when true, an item of a
// numbered list, a display, which holds one reference alone and draws it
// as a block, the start of a callout, a code block, the header of a table,
// a row of a table, a rule, which holds no text, or the definition of a
// footnote with its label. On the port the form is the line's prefix, `# `,
// `- `, `- [ ] ` or `- [x] `, `1. `, `:: ` or `::: `, the fence around the
// code, the bars of a row, or `[^label]: `, and a rule is the row `---`; in
// the model it is not text, so offsets count from the first letter. The text of a callout's start is its author, a newline, and
// its date. The text of a code block is its language, a newline, and its
// code. The text of a header or a row is its cells, each newline parting
// two of them.
type form =
  | Paragraph
  | Heading(int)
  | Item
  | Task(bool)
  | Numbered(numbered)
  | Display
  | Callout(callout)
  | Code(code)
  | Table(table)
  | Row
  | Rule
  | Footnote(string)

// A block marked `inCallout` sits in the callout whose start is the
// nearest one above it, with only marked blocks between.
type block = {id: id, form: form, content: text, inCallout?: bool}

// A place in the document: a plain-text offset inside a block.
type point = {block: id, offset: int}

// A caret is a selection whose two ends are one point. `pending` holds the
// marks the next typed character takes; at a mark boundary the same offset
// has one state per side, and `pending` says which. A selection of `cells`
// holds the cells of one table between the anchor's cell and the focus's,
// as two opposite corners, and not the text between the two points.
type selection = {anchor: point, focus: point, pending: array<kind>, cells?: bool}

// An atom: the name of a format the host knows, a value of the format's
// shape, and a placement, a JSON object the view owns. A formula is an atom
// of format latex whose value is its LaTeX source as a string. The core
// knows no format, reads no value but a string, and reads no key of a
// placement.
type atom = {format: string, value: JSON.t, placement: dict<JSON.t>}

// The text the box edits: the atom's value when it is a string.
let textOf = (atom: atom) =>
  switch atom.value {
  | String(text) => Some(text)
  | _ => None
  }

// The box: an atom whose source is being edited, and the caret in it. It
// exists only for a type that enters. The block selection stays where the
// box was entered from, and the atom caret is the live one.
type editing = {atom: id, offset: int}

// A use: the key `<atom id>.<slot>` and the id of the row the atom shows
// there. An atom holds no row id, and one row may stand under two keys.
type use = (string, string)

// The document a shortcut made, and the one typed before it: a backspace
// gives back `typed` while the blocks, atoms and selection are `made`'s.
type rec t = {
  blocks: array<block>,
  selection: option<selection>,
  atoms: dict<atom>,
  uses: array<use>,
  editing: option<editing>,
  shortcut?: shortcut,
  // A block editor holds one paragraph: it takes no form, no reference and
  // no second block.
  block?: bool,
}
and shortcut = {typed: t, made: t}

let isBlock = (doc: t) => doc.block == Some(true)

let isStart = (block: block) =>
  switch block.form {
  | Callout(_) => true
  | _ => false
  }

let isCode = (block: block) =>
  switch block.form {
  | Code(_) => true
  | _ => false
  }

// A block of fields and plain text: a callout's start or a code block. It
// holds no mark, and its first newline parts its first field from the rest.
let isPlain = (block: block) => isStart(block) || isCode(block)

let isIn = (block: block) => block.inCallout == Some(true)

let isHeader = (block: block) =>
  switch block.form {
  | Table(_) => true
  | _ => false
  }

let isRow = (block: block) => block.form == Row

let isNumbered = (form: form) =>
  switch form {
  | Numbered(_) => true
  | _ => false
  }

// An item, a task or a numbered item: a block of a list.
let isListed = (form: form) =>
  switch form {
  | Item | Task(_) | Numbered(_) => true
  | _ => false
  }

// A header or a row. A row belongs to the nearest header above it.
let isTable = (block: block) => isHeader(block) || isRow(block)

let find = (doc: t, id: id) => doc.blocks->Array.findIndexOpt(block => block.id == id)

let block = (doc: t, id: id) => doc.blocks->Array.find(block => block.id == id)
