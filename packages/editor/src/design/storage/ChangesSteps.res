open EpureVitest

// A section changed from a base: both as one `@id text` line per block,
// with the atoms and the uses each holds under `was` and `now`. What
// follows is each part of the changes; a part left out is empty.
type held = {atoms?: dict<JSON.t>, uses?: dict<string>}

type changed = {
  base: string,
  next: string,
  was?: held,
  now?: held,
  blocks?: string,
  removed?: array<string>,
  order: array<string>,
  atoms?: dict<JSON.t>,
  removedAtoms?: array<string>,
  uses?: dict<string>,
  removedUses?: array<string>,
}

given1("a section changed from a base", (_on, example: changed) => {
  let section = (blocks, held: option<held>): Section.t => {
    id: "s",
    blocks: IdentitySteps.lines(blocks)->Array.map(IdentitySteps.block),
    atoms: StorageSteps.pairs(held->Option.flatMap(held => held.atoms)),
    uses: Steps.usesOf(held->Option.flatMap(held => held.uses)),
  }
  let changes = Typed.changes(
    ~base=section(example.base, example.was),
    section(example.next, example.now),
  )
  let expected: Typed.changes = {
    blocks: example.blocks->Option.mapOr([], blocks =>
      IdentitySteps.lines(blocks)->Array.map(IdentitySteps.block)
    ),
    removed: example.removed->Option.getOr([]),
    order: example.order,
    atoms: StorageSteps.pairs(example.atoms),
    removedAtoms: example.removedAtoms->Option.getOr([]),
    uses: Steps.usesOf(example.uses),
    removedUses: example.removedUses->Option.getOr([]),
  }
  expect(changes).toEqual(expected)
})
