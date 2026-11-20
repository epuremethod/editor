// The port as the binding fills it for a host that passes no merge: the
// core's merge of a section, with an atom merged by the rules of the host's
// blocks.

// Named before `open Editor`, whose `Blocks` shadows this package's.
module ViewBlocks = Blocks

open Editor

let merge = (~blocks: ViewBlocks.t, ~text=?) => {
  let entries = Conflict.entries(~blocks, ~text?)
  (~base, ~local, ~remote) => Merger.section(~base, ~local, ~remote, ~entries)
}

// The port of a host that saves on its own: nothing is written through it.
let silent = (~blocks, ~text=?): Section.storage => {
  sections: [],
  update: _ => (),
  merge: merge(~blocks, ~text?),
}
