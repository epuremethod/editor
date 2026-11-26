// The section as the view holds it: the core's typed state, one tilia
// object for each atom, and the footnotes by label, written in place so
// that a change reaches only what reads the part that changed.

open Editor

type t = {
  mutable typed: Typed.t,
  atoms: dict<Rule.atom>,
  rules: dict<Rule.t>,
  footnotes: dict<Veils.footnote>,
}

// A key whose value did not change is not written: tilia would notify its
// readers for nothing. The placement and the uses of an atom merge this way.
let merge = (held: dict<'a>, next: dict<'a>) => {
  held
  ->Dict.keysToArray
  ->Array.forEach(key =>
    if !(next->Dict.has(key)) {
      held->Dict.delete(key)
    }
  )
  next->Dict.forEachWithKey((value, key) =>
    if held->Dict.get(key) != Some(value) {
      held->Dict.set(key, value)
    }
  )
}

// The uses of one atom, by key.
let usesOf = (uses: array<Doc.use>, id: string) => {
  let prefix = id ++ "."
  uses->Array.filter(((key, _)) => key->String.startsWith(prefix))->Dict.fromArray
}

let sync = (live: t) =>
  Tilia.batch(() => {
    let atoms = live.typed.doc.atoms
    let uses = live.typed.doc.uses
    merge(live.footnotes, Veils.number(live.typed.doc.blocks))
    live.atoms
    ->Dict.keysToArray
    ->Array.forEach(id =>
      if !(atoms->Dict.has(id)) {
        live.atoms->Dict.delete(id)
      }
    )
    atoms->Dict.forEachWithKey((atom, id) =>
      switch live.atoms->Dict.get(id) {
      | Some(held) =>
        if held.value != atom.value {
          held.value = atom.value
        }
        merge(held.placement, atom.placement)
        merge(held.uses, usesOf(uses, id))
        if held.format != atom.format {
          held.format = atom.format
        }
      | None =>
        live.atoms->Dict.set(
          id,
          {
            id,
            format: atom.format,
            value: atom.value,
            placement: Dict.copy(atom.placement),
            uses: usesOf(uses, id),
          },
        )
      }
    )
  })

let make = (~row: Section.t, ~doc: Doc.t, ~rules: dict<Rule.t>): t => {
  let live = Tilia.tilia({
    typed: Typed.make(~row, ~doc),
    atoms: Dict.make(),
    rules,
    footnotes: Dict.make(),
  })
  sync(live)
  live
}
