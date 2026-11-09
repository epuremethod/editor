open EpureVitest

// A file read into a section. `blocks` is the section as the editor holds
// it, one row each, and `atoms` what it holds beside them. `own` names the
// fences and the `:::` blocks that the host owns, each with its name as its
// format. Each of the `edits` changes the section as the editor hands it on.
// The file written after the last one must be `written`, or the `file`
// itself when no `written` is given.
type edit = {
  replace?: string,
  @as("with") with_?: string,
  after?: string,
  add?: string,
  remove?: string,
}

type page = {
  file: string,
  blocks?: array<string>,
  atoms?: dict<JSON.t>,
  own?: array<string>,
  edits?: array<edit>,
  written?: string,
}

let opening = /^(?:`{3,}|~{3,}|:{3,})\s*(\S+)/

let owner = (names: array<string>, line: string) =>
  opening
  ->RegExp.exec(line)
  ->Option.flatMap(found => found->RegExp.Result.matches->Array.getUnsafe(0))
  ->Option.flatMap(word => names->Array.includes(word) ? Some(word) : None)

let holds = (atom: Section.atom, text) =>
  switch atom.value {
  | String(value) => value->String.includes(text)
  | _ => false
  }

let rowHolding = (section: Section.t, text) =>
  switch section.blocks->Array.findIndex(((_, row)) => row->String.includes(text)) {
  | -1 => panic(`No block holds "${text}"`)
  | index => index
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
  | {after, add} =>
    let index = rowHolding(section, after) + 1
    {
      ...section,
      blocks: [
        ...section.blocks->Array.slice(~start=0, ~end=index),
        (`new${Int.toString(section.blocks->Array.length)}`, add),
        ...section.blocks->Array.slice(~start=index),
      ],
    }
  | {remove} =>
    let index = rowHolding(section, remove)
    {...section, blocks: section.blocks->Array.filterWithIndex((_, at) => at != index)}
  | _ => panic("An edit is replace with with, after with add, or remove")
  }

given1("a file read into a section", (_on, example: page) => {
  let page = Page.read(example.file, ~opaque=owner(example.own->Option.getOr([]), ...))
  let held = Storage.write(Storage.read(page.section), ~id="page")
  example.blocks->Option.forEach(blocks => {
    expect(held.blocks->Array.map(((_, row)) => row)).toEqual(blocks)
    expect(held.atoms).toEqual(StorageSteps.pairs(example.atoms))
  })
  let last = example.edits->Option.getOr([])->Array.reduce(held, changed)
  expect(Page.write(page, last)).toBe(example.written->Option.getOr(example.file))
})
