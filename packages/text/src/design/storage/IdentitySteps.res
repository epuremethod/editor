open EpureVitest

// A text read against a base: the base as one `@id text` line per block,
// the text as one block per line, and the section read, as `@id text`
// lines. A new block takes the first letter that no block of the base holds
// and no new block took before it.
type identity = {
  base: string,
  text: string,
  read: string,
  atoms?: dict<JSON.t>,
  uses?: dict<string>,
}

let labeled = /^@([a-z][a-z0-9]*)(?: (.*))?$/

let lines = (text: string) => text->String.trimEnd->String.split("\n")

let block = (line: string): Section.block =>
  switch labeled->RegExp.exec(line) {
  | Some(found) =>
    switch found->RegExp.Result.matches {
    | [Some(id), text] => (id, text->Option.getOr(""))
    | _ => panic(`The line "${line}" names no id`)
    }
  | None => panic(`The line "${line}" names no id`)
  }

let written = (section: Section.t) =>
  section.blocks
  ->Array.map(((id, text)) => text == "" ? `@${id}` : `@${id} ${text}`)
  ->Array.join("\n")

given1("a text read against a base", (_on, example: identity) => {
  let base: Section.t = {
    id: "s",
    blocks: lines(example.base)->Array.map(block),
    atoms: StorageSteps.pairs(example.atoms),
    uses: Steps.usesOf(example.uses),
  }
  let taken = Set.fromArray(base.blocks->Array.map(((id, _)) => id))
  let mint = () => {
    let rec free = index => {
      let id = Notation.letter(index)
      taken->Set.has(id) ? free(index + 1) : id
    }
    let id = free(0)
    taken->Set.add(id)
    id
  }
  let read = Identity.read(~base, lines(example.text), ~mint)
  expect(written(read)).toBe(example.read->String.trimEnd)
  expect(read.id).toBe(base.id)
  expect(read.atoms).toEqual(base.atoms)
  expect(read.uses).toEqual(base.uses)
})
