// What crosses the storage port. A section is the unit a host stores and
// shares: one id, a keyed array of blocks, each block its id and its text
// in canonical markdown, the atoms the blocks refer to, each its id, its
// format, its value and its placement, sorted by id, and the uses, the rows
// the atoms show, each under its key `<atom id>.<slot>`. The host never
// sees a mark and never reads a value.

type block = (Doc.id, string)

type atom = {id: Doc.id, format: string, value: JSON.t, placement: dict<JSON.t>}

type t = {id: Doc.id, blocks: array<block>, atoms: array<atom>, uses: array<Doc.use>}

// The port, as plain data. `sections` is what the host has given the editor
// to edit, in the order they read. `update` receives the sections a save
// changed, whole. `merge` is the three-way merge of a section: the row the
// editor last took, that row with the typed text over it, and the row that
// landed. The core gives a default one, `Merger.section`, and a host may
// pass its own. The core observes nothing and writes nothing back into
// `sections`: a rendering binding decides when to re-read it, and a host
// decides what to do with an update.
type storage = {
  sections: array<t>,
  update: array<t> => unit,
  merge: (~base: t, ~local: t, ~remote: t) => t,
}
