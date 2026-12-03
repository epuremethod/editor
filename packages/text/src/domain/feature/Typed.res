// The editor over the port: the current row, landed or saved, and the
// displayed document. The typed text is what the document holds that the
// row does not. An act that keeps the block list changes the document
// alone; one that changes it saves. A landed row goes through the host's
// merge, and its answer is displayed. The history holds the person's own
// acts, for undo and redo.

type t = {row: Section.t, doc: Doc.t, history: History.t}

let make = (~row: Section.t, ~doc: Doc.t): t => {row, doc, history: History.empty}

let ids = (doc: Doc.t) => doc.blocks->Array.map(block => block.id)

let shown = (state: t) => Storage.write(state.doc, ~id=state.row.id)

let save = (state: t, storage: Section.storage): t => {
  let section = shown(state)
  storage.update([section])
  {...state, row: section}
}

// Save timing follows the resulting block list: the same ids in the same
// order is typing, anything else is saved at once.
let act = (state: t, storage: Section.storage, edit: Doc.t => Doc.t): t => {
  let doc = edit(state.doc)
  let history = History.record(state.history, ~before=state.doc, ~after=doc)
  let next = {...state, doc, history}
  ids(doc) == ids(state.doc) ? next : save(next, storage)
}

let differs = (held, entry, ~key) =>
  held->Array.find(other => key(other) == key(entry)) != Some(entry)

// The blocks, atoms and uses that differ from the row, in the document's
// order. An atom differs by its format, its value or its placement, and a use
// by its row.
let typed = (state: t): Section.t => {
  let section = shown(state)
  {
    id: section.id,
    blocks: section.blocks->Array.filter(differs(state.row.blocks, _, ~key=((id, _)) => id)),
    atoms: section.atoms->Array.filter(
      differs(state.row.atoms, _, ~key=(atom: Section.atom) => atom.id),
    ),
    uses: section.uses->Array.filter(differs(state.row.uses, _, ~key=((key, _)) => key)),
  }
}

// What a host sends to a store that keeps a section entry by entry.
type changes = {
  blocks: array<Section.block>,
  removed: array<Doc.id>,
  order: array<Doc.id>,
  atoms: array<Section.atom>,
  removedAtoms: array<Doc.id>,
  uses: array<Doc.use>,
  removedUses: array<string>,
}

// The entries of `next` that `base` does not hold as they are, the keys
// `base` holds and `next` does not, and the order of the blocks.
let changes = (~base: Section.t, next: Section.t): changes => {
  let gone = (held, entries, ~key) =>
    held
    ->Array.filter(entry => !(entries->Array.some(other => key(other) == key(entry))))
    ->Array.map(key)
  let block = ((id, _): Section.block) => id
  let atom = (atom: Section.atom) => atom.id
  let use = ((key, _): Doc.use) => key
  {
    blocks: next.blocks->Array.filter(differs(base.blocks, _, ~key=block)),
    removed: gone(base.blocks, next.blocks, ~key=block),
    order: next.blocks->Array.map(block),
    atoms: next.atoms->Array.filter(differs(base.atoms, _, ~key=atom)),
    removedAtoms: gone(base.atoms, next.atoms, ~key=atom),
    uses: next.uses->Array.filter(differs(base.uses, _, ~key=use)),
    removedUses: gone(base.uses, next.uses, ~key=use),
  }
}

// An offset in the old text, in the new one: unchanged before the common
// prefix, shifted after the common suffix, and at the end of the changed
// span when it was inside it.
let mapped = (offset, ~old: string, ~new: string) => {
  let oldLength = old->String.length
  let newLength = new->String.length
  let prefix = Diff.commonPrefix(old, new, ~max=Math.Int.min(oldLength, newLength))
  let suffix = Diff.commonSuffix(old, new, ~max=Math.Int.min(oldLength, newLength) - prefix)
  if offset <= prefix {
    offset
  } else if offset >= oldLength - suffix {
    offset + newLength - oldLength
  } else {
    newLength - suffix
  }
}

let carried = (state: t, doc: Doc.t, point: Doc.point): option<Doc.point> =>
  switch (Doc.block(state.doc, point.block), Doc.block(doc, point.block)) {
  | (Some(was), Some(is)) =>
    Some({
      block: point.block,
      offset: mapped(point.offset, ~old=was.content.text, ~new=is.content.text),
    })
  | _ => None
  }

let land = (state: t, storage: Section.storage, remote: Section.t): t => {
  let answer = storage.merge(~base=state.row, ~local=shown(state), ~remote)
  let doc = Storage.read(answer)
  let selection = switch state.doc.selection {
  | Some({anchor, focus}) =>
    switch (carried(state, doc, anchor), carried(state, doc, focus)) {
    | (Some(anchor), Some(focus)) => Some({Doc.anchor, focus, pending: []})
    | _ => None
    }
  | None => None
  }
  let editing = switch state.doc.editing {
  | Some({atom, offset}) =>
    switch (
      state.doc.atoms->Dict.get(atom)->Option.flatMap(Doc.textOf),
      doc.atoms->Dict.get(atom)->Option.flatMap(Doc.textOf),
    ) {
    | (Some(old), Some(new)) => Some({Doc.atom, offset: mapped(offset, ~old, ~new)})
    | _ => None
    }
  | None => None
  }
  {row: remote, doc: {...doc, selection, editing}, history: History.close(state.history)}
}

// Goes back to `target` from `from`. When the section still shows `from`,
// `target` comes back as it was. Otherwise a row landed since, and the
// port's merge takes `from` as the base, the displayed section as the local,
// and `target` as the remote, so the edit that landed stays. A host with no
// row to land may keep the local in its merge. The caret goes where
// `target` had it, when its block is still there.
let travel = (state: t, storage: Section.storage, ~from: Doc.t, ~target: Doc.t, ~history) => {
  let base = Storage.write(from, ~id=state.row.id)
  let local = shown(state)
  let doc =
    local == base
      ? target
      : Storage.read(
          storage.merge(~base, ~local, ~remote=Storage.write(target, ~id=state.row.id)),
        )
  let held = (point: Doc.point) => Doc.block(doc, point.block)->Option.isSome
  let selection =
    target.selection->Option.filter(({anchor, focus}) => held(anchor) && held(focus))
  let next = {...state, doc: {...doc, selection}, history}
  ids(next.doc) == ids(state.doc) ? next : save(next, storage)
}

let undo = (state: t, storage: Section.storage): t =>
  switch History.undo(state.history) {
  | Some(({before, after}, history)) => travel(state, storage, ~from=after, ~target=before, ~history)
  | None => state
  }

let redo = (state: t, storage: Section.storage): t =>
  switch History.redo(state.history) {
  | Some(({before, after}, history)) => travel(state, storage, ~from=before, ~target=after, ~history)
  | None => state
  }
