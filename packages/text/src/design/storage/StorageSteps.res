open EpureVitest

// A stored section: its blocks, one markdown string each, its atoms and
// its uses, read into the model and written back. An atom is its format,
// its value of any shape, and its placement, a JSON object. Without `canonical` the round
// trip is the identity; with it, the blocks come back in the canonical
// form. A block editor's markdown is read and written as one block, and
// `text` is the plain text it holds once read, with no mark. `code` is the text of each
// code span once read, in order.
type roundTrip = {
  blocks: array<string>,
  canonical?: array<string>,
  block?: bool,
  text?: array<string>,
  code?: array<string>,
  atoms?: dict<JSON.t>,
  uses?: dict<string>,
}

let placementOf = (json: option<JSON.t>): dict<JSON.t> =>
  switch json {
  | Some(Object(placement)) => placement
  | None => Dict.make()
  | Some(_) => panic("A placement is a JSON object")
  }

let atomOf = (id, json: JSON.t): Section.atom =>
  switch json {
  | Object(fields) =>
    switch (fields->Dict.get("format"), fields->Dict.get("value")) {
    | (Some(String(format)), Some(value)) => {
        id,
        format,
        value,
        placement: placementOf(fields->Dict.get("placement")),
      }
    | _ => panic(`The atom ${id} has no format or no value`)
    }
  | _ => panic(`The atom ${id} is a format, a value and a placement`)
  }

// The port's atoms, sorted by id as the port writes them.
let pairs = (atoms: option<dict<JSON.t>>): array<Section.atom> =>
  atoms
  ->Option.getOr(Dict.make())
  ->Dict.toArray
  ->Array.toSorted(((a, _), (b, _)) => String.compare(a, b))
  ->Array.map(((id, json)) => atomOf(id, json))

let section = (blocks: array<string>, ~atoms, ~uses): Section.t => {
  id: "s",
  blocks: blocks->Array.mapWithIndex((text, index) => (Notation.letter(index), text)),
  atoms,
  uses,
}

// The text of each code span of the blocks, in order.
let codeOf = (blocks: array<Doc.block>) =>
  blocks->Array.flatMap(block =>
    block.content.marks
    ->Array.filter(mark => mark.kind == Code)
    ->Array.map(mark => block.content.text->String.slice(~start=mark.start, ~end=mark.stop))
  )

given1("a stored section", (_on, example: roundTrip) => {
  let expected = example.canonical->Option.getOr(example.blocks)
  switch example.block {
  | Some(true) =>
    let read = example.blocks->Array.map(markdown => Storage.readBlock(markdown, ~id="l"))
    expect(read->Array.map(Storage.writeBlock)).toEqual(expected)
    example.text->Option.forEach(text =>
      expect(read->Array.flatMap(doc => doc.blocks->Array.map(block => block.content))).toEqual(
        text->Array.map((text): Doc.text => {text, marks: []}),
      )
    )
  | _ =>
    let atoms = pairs(example.atoms)
    let uses = Steps.usesOf(example.uses)
    let read = Storage.read(section(example.blocks, ~atoms, ~uses))
    example.code->Option.forEach(code => expect(codeOf(read.blocks)).toEqual(code))
    let written = Storage.write(read, ~id="s")
    expect(written.blocks->Array.map(((_, text)) => text)).toEqual(expected)
    expect(written.atoms).toEqual(atoms)
    expect(written.uses).toEqual(uses)
  }
})

// An editor over a section: the document before, in the notation, the act,
// and the section `update` receives, one `@id text` line per block. `port`
// is the same section as its rows, the markdown of each block in order.
type edit = {
  before: string,
  @as("when") when_: JSON.t,
  update?: string,
  port?: array<string>,
  atoms?: dict<JSON.t>,
  atomsAfter?: dict<JSON.t>,
  uses?: dict<string>,
  usesAfter?: dict<string>,
}

let lines = (section: Section.t) =>
  section.blocks->Array.map(((id, text)) => `@${id} ${text}`)->Array.join("\n")

given1("an editor over a section", (_on, example: edit) => {
  let {doc} = Notation.read(example.before)
  let doc = {
    ...doc,
    atoms: Storage.readAtoms(pairs(example.atoms)),
    uses: Steps.usesOf(example.uses),
  }
  let received = ref([])
  let storage: Section.storage = {
    sections: [Storage.write(doc, ~id="s")],
    update: sections => received := sections,
    merge: (~base as _, ~local as _, ~remote) => remote,
  }
  let result = Steps.acts(example.when_)->Array.reduce(doc, (doc, said) => Steps.act(doc, said))
  Storage.commit(storage, ~id="s", result)
  switch (example.update, example.port) {
  | (None, None) => panic("an edit over a section says its update or its port")
  | _ => ()
  }
  example.update->Option.forEach(update =>
    expect(received.contents->Array.map(lines)->Array.join("\n")).toBe(update->String.trimEnd)
  )
  switch (example.port, received.contents) {
  | (Some(rows), [section]) => expect(section.blocks->Array.map(((_, row)) => row)).toEqual(rows)
  | (Some(_), _) => panic("one section was expected in the update")
  | (None, _) => ()
  }
  switch (example.atomsAfter, received.contents) {
  | (Some(atoms), [section]) => expect(section.atoms).toEqual(pairs(Some(atoms)))
  | (Some(_), _) => panic("one section was expected in the update")
  | (None, _) => ()
  }
  switch (example.usesAfter, received.contents) {
  | (Some(uses), [section]) => expect(section.uses).toEqual(Steps.usesOf(Some(uses)))
  | (Some(_), _) => panic("one section was expected in the update")
  | (None, _) => ()
  }
})
