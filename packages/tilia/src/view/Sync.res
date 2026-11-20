// One section a host keeps on a server, with no drawing in it: the view's
// state, the port filled with the editor's own merge, the save after a
// pause, the landing of a new section and the conflicts. `SectionEditor`
// draws it, and a binding with no React, such as radif's, opens it as it is.
//
// The host gives the section as it stands with a version, a token of its
// own that says which section this is. Versions are compared by value. The
// host receives each update as the whole section, with the version that
// stood at the first unsaved change.

// Named before `open Editor`, whose `Blocks` shadows this package's.
module ViewBlocks = Blocks

open Editor

type text = (~original: string, ~local: string, ~remote: string) => Merge.merged<string>

type t<'version> = {
  state: View.state,
  storage: Section.storage,
  // The merge a merge button offers.
  merge: Conflict.merge,
  // Whether text is typed that no update carried yet.
  unsaved: unit => bool,
  // Writes the typed text now.
  flush: unit => unit,
  // Stops the pause. The next change to the typed text starts it again.
  hold: unit => unit,
  // The section as it stands. It lands when its version is a new one, and
  // answers the blocks it rebuilt.
  land: (Section.t, 'version) => array<Doc.id>,
  // The conflicts the host keeps, oldest first.
  conflicts: array<Conflict.t> => unit,
  // Writes the typed text and stops the watch and the pause.
  close: unit => unit,
}

type held<'version> = {
  // The section the host gave last.
  mutable section: Section.t,
  // The version the editor shows.
  mutable landed: 'version,
  // The version that stood at the first unsaved change.
  mutable over: option<'version>,
  mutable waiting: option<timeoutId>,
  mutable conflicts: array<Conflict.t>,
}

let differs = (typed: Section.t) =>
  typed.blocks->Array.length > 0 || typed.atoms->Array.length > 0 || typed.uses->Array.length > 0

let make = (
  ~section: Section.t,
  ~version: 'version,
  ~onUpdate: (Section.t, 'version) => unit,
  ~pause: int=1000,
  ~blocks: array<ViewBlocks.t>=[],
  ~text: option<text>=?,
): t<'version> => {
  let state = View.prepare(section, ~blocks)
  let held = {section, landed: version, over: None, waiting: None, conflicts: []}
  let hold = () => {
    held.waiting->Option.forEach(clearTimeout)
    held.waiting = None
  }
  let storage: Section.storage = {
    sections: [],
    update: sections =>
      sections->Array.forEach(section => {
        hold()
        let over = held.over->Option.getOr(held.landed)
        held.over = None
        onUpdate(section, over)
      }),
    merge: Port.merge(~blocks=state.blocks, ~text?),
  }
  let unsaved = () => differs(View.typed(state))
  let flush = () => {
    hold()
    if unsaved() {
      View.save(state, storage)
    }
  }
  // The pause starts at the first unsaved change, and no later change
  // restarts it.
  let stops = Tilia.watch(
    () => View.typed(state),
    typed =>
      if differs(typed) {
        if held.over == None {
          held.over = Some(held.landed)
        }
        if held.waiting == None {
          held.waiting = Some(setTimeout(flush, pause))
        }
      },
  )
  let land = (section, version) => {
    held.section = section
    if version != held.landed {
      held.landed = version
      View.land(state, storage, section)
    } else {
      []
    }
  }
  // A save that ends in a conflict leaves the server's section as it
  // stood, while the editor still shows the edit. A new conflict lands the
  // section again, so the editor shows it as it stands.
  let conflicts = list =>
    if list != held.conflicts {
      let grew = list->Array.length > held.conflicts->Array.length
      held.conflicts = list
      View.conflicts(state, list)
      if grew {
        View.land(state, storage, held.section)->ignore
      }
    }
  let close = () => {
    flush()
    stops()
  }
  {
    state,
    storage,
    merge: Conflict.offers(~blocks=state.blocks, ~text?),
    unsaved,
    flush,
    hold,
    land,
    conflicts,
    close,
  }
}
