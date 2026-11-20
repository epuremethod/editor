open EpureVitest

// The blocks of several packages, `merging`, joined by one merge. The
// blocks the merge gives must be `merged`. A `file` read with them must hold
// `blocks`, one row each, and `atoms` beside them.
type example = {
  merging: array<Blocks.t>,
  merged?: Blocks.t,
  file?: string,
  blocks?: array<string>,
  atoms?: dict<JSON.t>,
}

given1("blocks merged", (_on, example: example) => {
  example.merged->Option.forEach(merged => expect(Blocks.merge(example.merging)).toEqual(merged))
  example.file->Option.forEach(file => {
    let page = Page.read(file, ~blocks=example.merging)
    let held = Storage.write(Storage.read(page.section), ~id="page")
    expect(held.blocks->Array.map(((_, row)) => row)).toEqual(example.blocks->Option.getOr([]))
    expect(held.atoms).toEqual(StorageSteps.pairs(example.atoms))
  })
})
