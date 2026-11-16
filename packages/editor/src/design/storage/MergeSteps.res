open EpureVitest

// Three sections merged: the base, the local and the remote, each as one
// `@id text` line per block, and the merged section. The atoms and the
// uses are written for each of the four. With `text: remote`, the host
// gives a merge of a text that answers the remote one.
type sides<'a> = {base: 'a, local: 'a, remote: 'a, merged: 'a}

type merge = {
  base: string,
  local: string,
  remote: string,
  merged: string,
  atoms?: sides<dict<JSON.t>>,
  uses?: sides<dict<string>>,
  text?: string,
}

type side = Base | Local | Remote | Merged

let of_ = (sides: sides<'a>, side) =>
  switch side {
  | Base => sides.base
  | Local => sides.local
  | Remote => sides.remote
  | Merged => sides.merged
  }

given1("three sections merged", (_on, example: merge) => {
  let section = (blocks, side): Section.t => {
    id: "s",
    blocks: IdentitySteps.lines(blocks)->Array.map(IdentitySteps.block),
    atoms: StorageSteps.pairs(example.atoms->Option.map(of_(_, side))),
    uses: Steps.usesOf(example.uses->Option.map(of_(_, side))),
  }
  let entries = switch example.text {
  | Some("remote") => {
      ...Merger.plain,
      text: (~original as _, ~local as _, ~remote) => Merger.Merged(remote),
    }
  | Some(other) => panic(`No merge of a text is named ${other}`)
  | None => Merger.plain
  }
  let merged = Merger.section(
    ~base=section(example.base, Base),
    ~local=section(example.local, Local),
    ~remote=section(example.remote, Remote),
    ~entries,
  )
  expect(merged).toEqual(section(example.merged, Merged))
})
