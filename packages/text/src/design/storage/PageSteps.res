open EpureVitest

// A file read into a section. `blocks` is the section as the editor holds
// it, one row each, and `atoms` what it holds beside them. `own` names the
// fences and the `:::` blocks that the host owns, each with its name as its
// format. `formats` names the formats the host knows for an atom in braces,
// and `notations` its shorter spellings. Each of the `edits` changes the
// section as the editor hands it on: a block added or moved goes `after` or
// `before` the block that holds that text, and an added block brings its
// `atoms`. A moved block keeps its id. An empty text names an empty block.
// The file written after the last one must be `written`, or the `file`
// itself when no `written` is given.
type edit = {
  replace?: string,
  @as("with") with_?: string,
  after?: string,
  before?: string,
  add?: string,
  move?: string,
  atoms?: dict<JSON.t>,
  remove?: string,
}

type page = {
  file: string,
  blocks?: array<string>,
  atoms?: dict<JSON.t>,
  own?: array<string>,
  formats?: array<string>,
  notations?: array<Blocks.notation>,
  edits?: array<edit>,
  written?: string,
}

// A section with no file, as `@id text` lines and its `atoms`. It is
// written as `file`. The file, or `edited` in its place, is read again over
// the section, and gives `read` and `atomsRead`, or the section itself. A
// new block or atom takes the first letter that is free.
type again = {
  section: string,
  atoms?: dict<JSON.t>,
  formats?: array<string>,
  notations?: array<Blocks.notation>,
  file: string,
  edited?: string,
  read?: string,
  atomsRead?: dict<JSON.t>,
}

// The callouts the course's host knows.
let kinds: array<Blocks.kind> =
  ["note", "settled", "proposed"]->Array.map(name => {Blocks.name, label: name})

let holds = (atom: Section.atom, text) =>
  switch atom.value {
  | String(value) => value->String.includes(text)
  | _ => false
  }

let rowHolding = (section: Section.t, text) =>
  switch section.blocks->Array.findIndex(((_, row)) =>
    text == "" ? row == "" : row->String.includes(text)
  ) {
  | -1 => panic(`No block holds "${text}"`)
  | index => index
  }

let put = (section: Section.t, edit: edit, block: Section.block): Section.t => {
  let index = switch (edit.after, edit.before) {
  | (Some(after), _) => rowHolding(section, after) + 1
  | (None, Some(before)) => rowHolding(section, before)
  | (None, None) => panic("A block added or moved goes after or before a block")
  }
  {
    ...section,
    blocks: [
      ...section.blocks->Array.slice(~start=0, ~end=index),
      block,
      ...section.blocks->Array.slice(~start=index),
    ],
  }
}

let changed = (section: Section.t, edit: edit): Section.t =>
  switch edit {
  | {replace: from, with_: to} =>
    switch section.atoms->Array.find(atom => holds(atom, from)) {
    | Some(found) => {
        ...section,
        atoms: section.atoms->Array.map(atom =>
          switch atom.value {
          | String(value) if atom.id == found.id => {
              ...atom,
              value: String(value->String.replace(from, to)),
            }
          | _ => atom
          }
        ),
      }
    | None =>
      let index = rowHolding(section, from)
      {
        ...section,
        blocks: section.blocks->Array.mapWithIndex(((id, row), at) => (
          id,
          at == index ? row->String.replace(from, to) : row,
        )),
      }
    }
  | {move} =>
    let index = rowHolding(section, move)
    let block = section.blocks->Array.getUnsafe(index)
    put(
      {...section, blocks: section.blocks->Array.filterWithIndex((_, at) => at != index)},
      edit,
      block,
    )
  | {add} =>
    put(
      {...section, atoms: [...section.atoms, ...StorageSteps.pairs(edit.atoms)]},
      edit,
      (`new${Int.toString(section.blocks->Array.length)}`, add),
    )
  | {remove} =>
    let index = rowHolding(section, remove)
    {...section, blocks: section.blocks->Array.filterWithIndex((_, at) => at != index)}
  | _ => panic("An edit is replace with with, add or move with after or before, or remove")
  }

given1("a file read into a section", (_on, example: page) => {
  let page = Page.read(
    example.file,
    ~blocks=[
      {
        kinds,
        colons: example.own->Option.getOr([])->Array.map(key => (key, key))->Dict.fromArray,
        formats: ?example.formats,
        notations: ?example.notations,
      },
    ],
  )
  let held = Storage.write(Storage.read(page.section), ~id="page")
  example.blocks->Option.forEach(blocks => {
    expect(held.blocks->Array.map(((_, row)) => row)).toEqual(blocks)
    expect(held.atoms).toEqual(StorageSteps.pairs(example.atoms))
  })
  let last = example.edits->Option.getOr([])->Array.reduce(held, changed)
  expect(Page.write(page, last)).toBe(example.written->Option.getOr(example.file))
})

given1("a section written to a file and read again", (_on, example: again) => {
  let section: Section.t = {
    id: "s",
    blocks: IdentitySteps.lines(example.section)->Array.map(IdentitySteps.block),
    atoms: StorageSteps.pairs(example.atoms),
    uses: [],
  }
  let read = (text, ~base=?, ~mint=?) =>
    Page.read(
      text,
      ~blocks=[{kinds, formats: ?example.formats, notations: ?example.notations}],
      ~base?,
      ~mint?,
    )
  let file = Page.write(read(""), section)
  expect(file).toBe(example.file)
  let taken = Set.fromArray(
    [...section.blocks->Array.map(((id, _)) => id), ...section.atoms->Array.map(atom => atom.id)],
  )
  let mint = () => {
    let rec free = index => {
      let id = Notation.letter(index)
      taken->Set.has(id) ? free(index + 1) : id
    }
    let id = free(0)
    taken->Set.add(id)
    id
  }
  let page = read(example.edited->Option.getOr(file), ~base=section, ~mint)
  let held = Storage.write(Storage.read(page.section), ~id=page.section.id)
  expect(IdentitySteps.written(held)).toBe(
    example.read->Option.getOr(example.section)->String.trimEnd,
  )
  expect(held.atoms).toEqual(
    StorageSteps.pairs(example.atomsRead->Option.isSome ? example.atomsRead : example.atoms),
  )
})
