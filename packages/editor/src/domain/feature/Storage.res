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

let read = (section: Section.t): Doc.t => {
  blocks: section.blocks->Array.map(((id, line)) => {
    let (form, text) = Form.read(line)
    {Doc.id, form, content: Inline.read(text, ~notation=false).text}
  }),
  selection: None,
  atoms: readAtoms(section.atoms),
  uses: section.uses,
  editing: None,
}

let write = (doc: Doc.t, ~id: Doc.id): Section.t => {
  id,
  blocks: doc.blocks->Array.map(block => (
    block.id,
    Form.write(block.form, Inline.write(block.content, ~notation=false)),
  )),
  atoms: writeAtoms(doc.atoms),
  uses: doc.uses,
}

// Hands the host the section an edit changed.
let commit = (storage: Section.storage, ~id: Doc.id, doc: Doc.t) =>
  storage.update([write(doc, ~id)])
