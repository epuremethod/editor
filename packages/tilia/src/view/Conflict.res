// What a host hands the view about a conflicted section, and how the view
// lays it out. A conflict is two whole sections: the original, the row the
// person's edit was made over, and the local one, the person's edit. The
// third version is the section as it stands. The view labels the first two
// Before and Your edit.

// Named before `open Editor`, whose `Blocks` shadows this package's.
module ViewBlocks = Blocks

open Editor

type t = {original: Section.t, local: Section.t}

type merged<'v> = Merge.merged<'v> = Merged('v) | Conflict

// An atom as a version holds it: the atom, and its uses by key. A use
// belongs to its atom, so a use that differs is a difference of the atom.
type held = {atom: Section.atom, uses: array<Doc.use>}

// The host's merge of one entry: its three values, `None` where a version
// does not hold it. `Merged(None)` removes the entry.
type merge = {
  block: (
    ~original: option<string>,
    ~local: option<string>,
    ~current: option<string>,
  ) => merged<option<string>>,
  atom: (
    ~original: option<held>,
    ~local: option<held>,
    ~current: option<held>,
  ) => merged<option<held>>,
}

let none: merge = {
  block: (~original as _, ~local as _, ~current as _) => Conflict,
  atom: (~original as _, ~local as _, ~current as _) => Conflict,
}

// One part of an atom changed on both sides, as radif merges a part of a
// compound: equal sides agree; a part with no merge conflicts; a part one
// side changed is taken only when it is the one part that differs; and a
// part both sides changed goes to its merge.
let part = (~was, ~mine, ~theirs, ~differ, ~merge) =>
  if mine == theirs {
    Merged(mine)
  } else {
    switch merge {
    | None => Conflict
    | Some(_) if mine == was || theirs == was =>
      differ == 1 ? Merged(mine == was ? theirs : mine) : Conflict
    | Some(merge) => merge(~original=was, ~local=mine, ~remote=theirs)
    }
  }

// The merge of an atom over the rules of the host's blocks, as radif
// merges it. The
// atom's value and placement are one compound, merged whole but for its
// parts: the value by its rule's merge when the three hold one format, and
// the placement field by field. The uses are entries of their own, each
// merged whole by its key.
let atom = (~blocks: ViewBlocks.t) =>
  (~original: option<held>, ~local: option<held>, ~current: option<held>): merged<option<held>> => {
    let bare = (held: option<held>) => held->Option.map(held => held.atom)
    let compound = switch Merge.whole(
      ~original=bare(original),
      ~local=bare(local),
      ~remote=bare(current),
    ) {
    | Merged(atom) => Merged(atom)
    | Conflict =>
      switch (bare(original), bare(local), bare(current)) {
      | (Some(was), Some(mine), Some(theirs)) =>
        let value = (atom: Section.atom) => (atom.format, atom.value)
        let differ =
          (value(mine) != value(theirs) ? 1 : 0) + (mine.placement != theirs.placement ? 1 : 0)
        let merge =
          was.format == mine.format && mine.format == theirs.format
            ? ViewBlocks.rules(blocks)
              ->Dict.get(was.format)
              ->Option.flatMap(rule => rule.merge)
              ->Option.map(merge =>
                (~original as (_, original), ~local as (_, local), ~remote as (_, remote)) =>
                  switch merge(~original, ~local, ~remote) {
                  | Merged(merged) => Merged((was.format, merged))
                  | Conflict => Conflict
                  }
              )
            : None
        let values = part(
          ~was=value(was),
          ~mine=value(mine),
          ~theirs=value(theirs),
          ~differ,
          ~merge,
        )
        let placements = part(
          ~was=was.placement,
          ~mine=mine.placement,
          ~theirs=theirs.placement,
          ~differ,
          ~merge=Some(Merge.placement),
        )
        switch (values, placements) {
        | (Merged((format, value)), Merged(placement)) =>
          Merged(Some({...theirs, format, value, placement}))
        | _ => Conflict
        }
      | _ => Conflict
      }
    }
    let usesOf = (held: option<held>) => held->Option.mapOr([], held => held.uses)
    let rowOf = (held, key) =>
      usesOf(held)->Array.find(((other, _)) => other == key)->Option.map(((_, row)) => row)
    let keys =
      [current, local, original]
      ->Array.flatMap(usesOf)
      ->Array.map(((key, _)) => key)
      ->Array.reduce([], (keys, key) =>
        keys->Array.includes(key) ? keys : keys->Array.concat([key])
      )
    let uses = keys->Array.reduce(Merged([]), (merged, key) =>
      switch (
        merged,
        Merge.whole(
          ~original=rowOf(original, key),
          ~local=rowOf(local, key),
          ~remote=rowOf(current, key),
        ),
      ) {
      | (Merged(uses), Merged(Some(row))) => Merged(uses->Array.concat([(key, row)]))
      | (Merged(uses), Merged(None)) => Merged(uses)
      | _ => Conflict
      }
    )
    switch (compound, uses) {
    | (Merged(Some(atom)), Merged(uses)) => Merged(Some({atom, uses}))
    | (Merged(None), Merged(_)) => Merged(None)
    | _ => Conflict
    }
  }

// The entry merges of a section, for the core's merge: an atom merges over
// the rules of the host's blocks, a use whole, and a block by `text`.
let entries = (~blocks: ViewBlocks.t, ~text=Merge.text): Merger.entries => {
  let merge = atom(~blocks)
  let held = atom => Some({atom, uses: []})
  {
    text,
    atom: (~original, ~local, ~remote) =>
      switch merge(~original=held(original), ~local=held(local), ~current=held(remote)) {
      | Merged(Some({atom})) => Merged(atom)
      | Merged(None) | Conflict => Conflict
      },
    use: Merger.whole,
  }
}

// The merge a merge button offers when the host gives none: a block that
// the three versions hold merges by `text`, any other block merges whole,
// and an atom merges over the rules.
let offers = (~blocks: ViewBlocks.t, ~text=Merge.text): merge => {
  block: (~original, ~local, ~current) =>
    switch (original, local, current) {
    | (Some(original), Some(local), Some(remote)) =>
      switch text(~original, ~local, ~remote) {
      | Merged(text) => Merged(Some(text))
      | Conflict => Conflict
      }
    | _ => Merge.whole(~original, ~local, ~remote=current)
    },
  atom: atom(~blocks),
}

type which = Original | Local

let label = which =>
  switch which {
  | Original => "Before"
  | Local => "Your edit"
  }

let key = which =>
  switch which {
  | Original => "original"
  | Local => "local"
  }

type values<'v> = {original: option<'v>, local: option<'v>, current: option<'v>}

type entry =
  | Block({id: Doc.id, values: values<string>})
  | Atom({id: Doc.id, values: values<held>})

let idOf = entry =>
  switch entry {
  | Block({id}) | Atom({id}) => id
  }

let kindOf = entry =>
  switch entry {
  | Block(_) => "block"
  | Atom(_) => "atom"
  }

let differs = ({original, local, current}: values<'v>) => !(original == local && local == current)

let shows = entry =>
  switch entry {
  | Block({values}) => differs(values)
  | Atom({values}) => differs(values)
  }

// The version the current one equals, if any. Before wins when both match,
// which only happens when nothing differs.
let equalOf = ({original, local, current}: values<'v>): option<which> =>
  switch current {
  | None => None
  | Some(_) if current == original => Some(Original)
  | Some(_) if current == local => Some(Local)
  | _ => None
  }

let currentEquals = entry =>
  switch entry {
  | Block({values}) => equalOf(values)
  | Atom({values}) => equalOf(values)
  }

let localEqualsOriginal = entry =>
  switch entry {
  | Block({values: {original, local}}) => local != None && local == original
  | Atom({values: {original, local}}) => local != None && local == original
  }

// One block's place in the layout, with the entries drawn above it: the
// block itself, then the atoms its versions name. `current` says whether
// the section holds the block.
type placed = {block: Doc.id, current: bool, entries: array<entry>}

let lineOf = (section: Section.t, id) =>
  section.blocks->Array.find(((other, _)) => other == id)->Option.map(((_, line)) => line)

let usesOf = (section: Section.t, id) => {
  let prefix = id ++ "."
  section.uses->Array.filter(((key, _)) => key->String.startsWith(prefix))
}

let atomOf = (section: Section.t, id): option<held> =>
  section.atoms
  ->Array.find(atom => atom.id == id)
  ->Option.map(atom => {atom, uses: usesOf(section, id)})

let named: string => array<
  string,
> = %raw(`line => [...line.matchAll(/\{\{([^}]+)\}\}/g)].map(m => m[1])`)

// Every block any of the three holds, in the current order. A block only a
// version holds comes after the nearest block before it there that is
// already placed, or first when none is.
let order = (~current: Section.t, ~versions: array<Section.t>): array<Doc.id> => {
  let ids = current.blocks->Array.map(((id, _)) => id)
  versions->Array.forEach(version => {
    let theirs = version.blocks->Array.map(((id, _)) => id)
    theirs->Array.forEachWithIndex((id, index) =>
      if !(ids->Array.includes(id)) {
        let before =
          theirs
          ->Array.slice(~start=0, ~end=index)
          ->Array.findLast(other => ids->Array.includes(other))
        let at = switch before {
        | Some(other) => ids->Array.indexOf(other) + 1
        | None => 0
        }
        ids->Array.splice(~start=at, ~remove=0, ~insert=[id])
      }
    )
  })
  ids
}

let layout = (conflict: t, ~current: Section.t): array<placed> => {
  let sides = [current, conflict.local, conflict.original]
  let seen = []
  order(~current, ~versions=[conflict.local, conflict.original])->Array.map(id => {
    let values = {
      original: lineOf(conflict.original, id),
      local: lineOf(conflict.local, id),
      current: lineOf(current, id),
    }
    let atoms =
      [values.current, values.local, values.original]
      ->Array.filterMap(line => line)
      ->Array.flatMap(named)
      ->Array.filter(atom =>
        if seen->Array.includes(atom) || sides->Array.every(side => atomOf(side, atom) == None) {
          false
        } else {
          seen->Array.push(atom)
          true
        }
      )
      ->Array.map(atom => Atom({
        id: atom,
        values: {
          original: atomOf(conflict.original, atom),
          local: atomOf(conflict.local, atom),
          current: atomOf(current, atom),
        },
      }))
    {block: id, current: values.current != None, entries: [Block({id, values}), ...atoms]}
  })
}

// What the host's merge answers for an entry, when it differs from the
// section: the value a merge button writes.
let offered = (merge: merge, entry): option<entry> =>
  switch entry {
  | Block({id, values}) =>
    switch merge.block(~original=values.original, ~local=values.local, ~current=values.current) {
    | Merged(value) if value != values.current =>
      Some(Block({id, values: {...values, current: value}}))
    | _ => None
    }
  | Atom({id, values}) =>
    switch merge.atom(~original=values.original, ~local=values.local, ~current=values.current) {
    | Merged(value) if value != values.current =>
      Some(Atom({id, values: {...values, current: value}}))
    | _ => None
    }
  }

let without = (entries, id, ~key) => entries->Array.filter(entry => key(entry) != id)

// The section with one entry's new current value: replaced, inserted
// after the nearest block before it in the person's edit, or removed. The
// atoms an inserted block names come from the person's edit when the
// section lacks them.
let write = (section: Section.t, conflict: t, entry): Section.t =>
  switch entry {
  | Block({id, values: {current: None}}) => {
      ...section,
      blocks: section.blocks->without(id, ~key=((id, _)) => id),
    }
  | Block({id, values: {current: Some(line)}}) =>
    let adopted = named(line)->Array.filterMap(atom =>
      switch (section.atoms->Array.find(held => held.id == atom), atomOf(conflict.local, atom)) {
      | (None, Some(found)) => Some(found)
      | _ => None
      }
    )
    let atoms = section.atoms->Array.concat(adopted->Array.map(found => found.atom))
    let uses = section.uses->Array.concat(adopted->Array.flatMap(found => found.uses))
    let blocks = switch section.blocks->Array.findIndex(((other, _)) => other == id) {
    | -1 =>
      let theirs = conflict.local.blocks->Array.map(((id, _)) => id)
      let index = theirs->Array.indexOf(id)
      let before =
        theirs
        ->Array.slice(~start=0, ~end=Math.Int.max(index, 0))
        ->Array.findLast(other => section.blocks->Array.some(((held, _)) => held == other))
      let at = switch before {
      | Some(other) => section.blocks->Array.findIndex(((held, _)) => held == other) + 1
      | None => 0
      }
      section.blocks->Array.toSpliced(~start=at, ~remove=0, ~insert=[(id, line)])
    | at => section.blocks->Array.with(at, (id, line))
    }
    {...section, blocks, atoms, uses}
  | Atom({id, values: {current: None}}) => {
      ...section,
      atoms: section.atoms->without(id, ~key=(atom: Section.atom) => atom.id),
    }
  | Atom({id, values: {current: Some({atom, uses})}}) =>
    let prefix = id ++ "."
    {
      ...section,
      atoms: switch section.atoms->Array.findIndex(held => held.id == id) {
      | -1 => section.atoms->Array.concat([atom])
      | at => section.atoms->Array.with(at, atom)
      },
      uses: section.uses
      ->Array.filter(((key, _)) => !(key->String.startsWith(prefix)))
      ->Array.concat(uses),
    }
  }

// The merge act: the document with the entry's merged value, its selection
// kept where its blocks still are.
let merged = (doc: Doc.t, conflict: t, entry): Doc.t => {
  let next = Storage.read(write(Storage.write(doc, ~id=""), conflict, entry))
  let holds = (point: Doc.point) => Doc.block(next, point.block) != None
  {
    ...next,
    selection: doc.selection->Option.filter(({anchor, focus}) => holds(anchor) && holds(focus)),
  }
}
