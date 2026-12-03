// The two crossings of the port: a section read into the model, and the
// model written back as a section. Markdown on the outside, runs inside.
// An atom's format, value and placement, and the uses, cross as they are.

let readAtoms = (atoms: array<Section.atom>): dict<Doc.atom> =>
  atoms
  ->Array.map(({id, format, value, placement}) => (id, {Doc.format, value, placement}))
  ->Dict.fromArray

// Sorted by id, so two copies of a section agree on the order of a field
// whose order means nothing.
let writeAtoms = (atoms: dict<Doc.atom>): array<Section.atom> =>
  atoms
  ->Dict.toArray
  ->Array.toSorted(((a, _), (b, _)) => String.compare(a, b))
  ->Array.map(((id, {format, value, placement})): Section.atom => {
    id,
    format,
    value,
    placement,
  })

// A row in a callout starts with `> `, or is `>` alone when it is empty,
// and so does each line of a code block's row. It sits in the callout
// whose start is above it; with none, it is an ordinary block.
let inside = (row: string) => {
  let lines = row->String.split("\n")
  lines->Array.every(line => line == ">" || line->String.startsWith("> "))
    ? Some(lines->Array.map(line => line->String.slice(~start=2))->Array.join("\n"))
    : None
}

// The row of a block in a callout, the mirror of `inside`.
let quoted = (row: string) =>
  row->String.split("\n")->Array.map(line => line == "" ? ">" : "> " ++ line)->Array.join("\n")

// A numbered list on the port may write any numbers, such as one before
// every item: each item under the first takes the next number.
let read = (section: Section.t): Doc.t => {
  let open_ = ref(false)
  // The open table: its number of columns, and whether it is in a callout.
  let table = ref(None)
  {
    blocks: section.blocks->Array.map(((id, line)) => {
      let (marked, line) = switch inside(line) {
      | Some(rest) => (true, rest)
      | None => (false, line)
      }
      let (form, text) = Form.read(line)
      let row = switch (table.contents, form) {
      | (Some((columns, inside)), Paragraph) if inside == marked && Table.isRow(line) => Some(columns)
      | _ => None
      }
      let (form, content) = switch (form, row) {
      | (Table({aligns}), _) =>
        let columns = aligns->Array.length
        table := Some((columns, marked))
        (form, Table.content(text, ~columns))
      | (_, Some(columns)) => (Doc.Row, Table.content(line, ~columns))
      | (Callout(_) | Code(_), _) =>
        table := None
        (form, {Doc.text, marks: []})
      | _ =>
        table := None
        (form, Inline.read(text, ~notation=false).text)
      }
      let inCallout = switch form {
      | Callout(_) =>
        open_ := true
        false
      | _ =>
        open_ := open_.contents && marked
        open_.contents
      }
      {Doc.id, form, content, inCallout: ?(inCallout ? Some(true) : None)}
    })
    ->Numbering.renumber,
    selection: None,
    atoms: readAtoms(section.atoms),
    uses: section.uses,
    editing: None,
  }
}

// The row of a block: each line of a block in a callout behind `> `, and
// a block outside one that starts with `>` behind a backslash.
let row = (block: Doc.block) => {
  let line = switch block.form {
  | Callout(_) | Code(_) => Form.write(block.form, block.content.text)
  | Table(_) | Row => Table.write(block.form, block.content)
  | form => Form.write(form, Inline.write(block.content, ~notation=false))
  }
  Doc.isIn(block)
    ? quoted(line)
    : line->String.startsWith(">")
    ? "\\" ++ line
    : line
}

let write = (doc: Doc.t, ~id: Doc.id): Section.t => {
  id,
  blocks: doc.blocks->Array.map(block => (block.id, row(block))),
  atoms: writeAtoms(doc.atoms),
  uses: doc.uses,
}

// A block editor crosses as its markdown alone: one paragraph, with no form
// and no reference.
let readBlock = (markdown: string, ~id: Doc.id): Doc.t => {
  blocks: [
    {
      Doc.id,
      form: Paragraph,
      content: Inline.read(markdown, ~notation=false, ~references=false).text,
    },
  ],
  selection: None,
  atoms: Dict.make(),
  uses: [],
  editing: None,
  block: true,
}

let writeBlock = (doc: Doc.t): string =>
  doc.blocks
  ->Array.map(block => Inline.write(block.content, ~notation=false, ~references=false))
  ->Array.join(" ")

// Hands the host the section an edit changed.
let commit = (storage: Section.storage, ~id: Doc.id, doc: Doc.t) =>
  storage.update([write(doc, ~id)])
