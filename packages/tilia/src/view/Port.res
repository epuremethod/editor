// The port as the binding fills it for a host that passes no merge: the
// core's merge of a section, with an atom merged by the host's rules.

open Editor

let merge = (~rules: dict<Rule.t>=Dict.make(), ~text=?) => {
  let entries = Conflict.entries(~rules, ~text?)
  (~base, ~local, ~remote) => Merger.section(~base, ~local, ~remote, ~entries)
}

// The port of a host that saves on its own: nothing is written through it.
let silent = (~rules=?, ~text=?): Section.storage => {
  sections: [],
  update: _ => (),
  merge: merge(~rules?, ~text?),
}
