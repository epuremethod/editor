// One section open in the editor, over a radif client: the view's state,
// the port filled with the section's record, the save after a pause, the
// rows of its pastes written with it, the rows that land, and the
// conflicts radif keeps. The croquis and the scenarios both open a section
// through it.

open RadifDb.App
open RadifDb.Data
open Editor

let outcome = (run: Reply.outcome<'a> => unit): promise<'a> =>
  Promise.make((resolve, reject) =>
    run({
      ok: resolve,
      error: refusal => reject(JsError.make(Radif.Refusal.text(refusal.reason))),
    })
  )

// ── the port ────────────────────────────────────────────────────────────

let port = (section: RadifStore.Section.t): Section.t => {
  id: section.entity.id,
  blocks: section.section.blocks->Array.map(block => (block.id, block.text)),
  atoms: section.section.atoms->Array.map((atom): Section.atom => {
    let (format, value) = atom.value
    let placement = switch atom.placement {
    | (_, Object(placement)) => placement
    | _ => Dict.make()
    }
    {id: atom.id, format, value, placement}
  }),
  uses: section.section.uses->Array.map(use => (use.slot, use.row)),
}

// The record's part of a section, as the port gives it. The placement is
// a JSON object in radif's own format `placement`.
let stored = (port: Section.t): RadifStore.Section.part => {
  blocks: port.blocks->Array.map(((id, text)): RadifStore.Block.t => {id, text}),
  atoms: port.atoms->Array.map(({id, format, value, placement}): RadifStore.Atom.t => {
    id,
    value: (format, value),
    placement: ("placement", Object(placement)),
  }),
  uses: port.uses->Array.map(((slot, row)): RadifStore.Use.t => {slot, row}),
}

// The uses written are those whose atom the section still holds: the core
// keeps a use whose atom is gone, so that undo finds it, and the record
// drops it. A key is the atom's id, a dot, and the slot.
let written = (section: RadifStore.Section.t, port: Section.t): RadifStore.Section.t => {
  let holds = ((key, _)) => port.atoms->Array.some(atom => key->String.startsWith(atom.id ++ "."))
  {...section, section: stored({...port, uses: port.uses->Array.filter(holds)})}
}

// A block, an atom or a use changed here since the last write keeps the
// local one: what arrived is older than what the person typed, and the
// next write carries it. Anything else takes what arrived. One made here
// and not yet written, such as the atom of a paste into an empty
// paragraph, stays after the one it follows here.
let merge = (~base: Section.t, ~local: Section.t, ~remote: Section.t): Section.t => {
  let keep = (base, local, remote, ~key) => {
    let find = (entries, id) => entries->Array.find(entry => key(entry) == id)
    let merged = remote->Array.map(entry =>
      switch (find(base, key(entry)), find(local, key(entry))) {
      | (Some(was), Some(here)) if was != here => here
      | _ => entry
      }
    )
    local->Array.forEachWithIndex((entry, index) =>
      if find(base, key(entry)) == None && find(remote, key(entry)) == None {
        let before =
          local
          ->Array.slice(~start=0, ~end=index)
          ->Array.findLast(previous => find(merged, key(previous)) != None)
        let at = switch before {
        | Some(previous) => merged->Array.findIndex(other => key(other) == key(previous)) + 1
        | None => 0
        }
        merged->Array.splice(~start=at, ~remove=0, ~insert=[entry])
      }
    )
    merged
  }
  {
    id: remote.id,
    blocks: keep(base.blocks, local.blocks, remote.blocks, ~key=((id, _)) => id),
    atoms: keep(base.atoms, local.atoms, remote.atoms, ~key=(atom: Section.atom) => atom.id),
    uses: keep(base.uses, local.uses, remote.uses, ~key=((key, _)) => key),
  }
}

// ── the conflicts ───────────────────────────────────────────────────────

// Radif's word merge, as the merge of a rule's data.
let prose = (~original, ~local, ~remote): TiliaEditor.Merge.merged<string> =>
  switch Merge.prose(~original, ~local, ~remote) {
  | Merged(text) => Merged(text)
  | Clash => Conflict
  }

let custom = (merge: TiliaEditor.Rule.merger): Merge.custom =>
  (~original, ~local, ~remote) =>
    switch merge(~original, ~local, ~remote) {
    | Merged(value) => Merged(value)
    | Conflict => Clash
    }

// The placement as radif stores it: a JSON object in the format
// `placement`.
let placement: TiliaEditor.Rule.merger = (~original, ~local, ~remote) =>
  switch (original, local, remote) {
  | (Object(original), Object(local), Object(remote)) =>
    switch TiliaEditor.Merge.placement(~original, ~local, ~remote) {
    | Merged(placement) => Merged(Object(placement))
    | Conflict => Conflict
    }
  | _ => Conflict
  }

// The merges radif runs on a row that lands: one for each format whose
// rule has one, and the placement's.
let merges = (~rules: dict<TiliaEditor.Rule.t>): dict<Merge.custom> =>
  rules
  ->Dict.toArray
  ->Array.filterMap(((format, rule)) => rule.merge->Option.map(merge => (format, custom(merge))))
  ->Array.concat([("placement", custom(placement))])
  ->Dict.fromArray

// The merge a merge button writes: a block that all three hold merges its
// words through radif, any other block merges whole, and an atom merges as
// radif merges it, through the same rules.
let merging = (~rules): TiliaEditor.Conflict.merge => {
  block: (~original, ~local, ~current) =>
    switch (original, local, current) {
    | (Some(original), Some(mine), Some(remote)) =>
      switch Merge.prose(~original, ~local=mine, ~remote) {
      | Merged(text) => Merged(Some(text))
      | Clash => Conflict
      }
    | _ => TiliaEditor.Merge.whole(~original, ~local, ~remote=current)
    },
  atom: TiliaEditor.Conflict.atom(~rules),
}

let conflictsOf = (binding: RadifTilia.t, id) =>
  switch binding.conflicts(RadifStore.Section.klass, Some(id)) {
  | Radif.Loaded({data}) =>
    data->Array.map(({original, local}): TiliaEditor.Conflict.t => {
      original: port(original),
      local: port(local),
    })
  | _ => []
  }

// ── the section ─────────────────────────────────────────────────────────

// A record is plain JSON data. A copy leaves the live record, which tilia
// wraps and every fold writes into.
let copy: Radif.record => Radif.record = %raw(`record => JSON.parse(JSON.stringify(record))`)

type t = {
  client: Client.t,
  binding: RadifTilia.t,
  state: TiliaEditor.View.state,
  /** The live record the binding hands out: every fold lands on it. */
  section: RadifStore.Section.t,
  mutable storage: Section.storage,
  /** The record as it stood when the first unsaved change was typed. A
      save writes over it, so radif merges what landed since. */
  mutable typedOn: option<Radif.record>,
  mutable saved: int,
  /** Blocks a delivery changed on screen. */
  mutable changed: int,
  /** Blocks a fold left alone because they had changed here since the
      last write. */
  mutable held: int,
  /** Typed text that nothing wrote yet. */
  mutable pending: bool,
  /** The pause: restarted by every act, fires when the person stops. */
  mutable quiet: option<timeoutId>,
  /** The cap: started by the first unsaved change, restarted by nothing. */
  mutable cap: option<timeoutId>,
  /** Stops the watches `make` set up. */
  mutable stops: array<unit => unit>,
}

// A save goes out when the person pauses for one second, and no later
// than one second after the first unsaved change.
let pause = 1_000
let atMost = 1_000

// Writes the typed text now.
let flush = (self: t) =>
  if self.pending {
    self.pending = false
    self.quiet->Option.forEach(clearTimeout)
    self.cap->Option.forEach(clearTimeout)
    self.quiet = None
    self.cap = None
    TiliaEditor.View.save(self.state, self.storage)
  }

// Done: the typed text is written, then every conflict of the section
// leaves.
/** Closes the section: writes what was typed, then stops its watches and
    timers. Nothing lands on it after. Its conflicts query is no longer
    observed, so the binding tears its channel down at its next eviction. */
let close = (self: t) => {
  flush(self)
  self.stops->Array.forEach(stop => stop())
  self.stops = []
  self.quiet->Option.forEach(clearTimeout)
  self.quiet = None
  self.cap->Option.forEach(clearTimeout)
  self.cap = None
}

let done = async (self: t) => {
  flush(self)
  await outcome(reply => self.client.resolve(~id=self.section.entity.id, reply))
}

let make = (
  ~client: Client.t,
  ~binding: RadifTilia.t,
  ~rules: dict<TiliaEditor.Rule.t>,
  ~images: option<Images.t>=?,
  first: RadifStore.Section.t,
) => {
  let self = Tilia.tilia({
    client,
    binding,
    state: TiliaEditor.View.prepare(port(first), ~rules),
    section: first,
    storage: {sections: [], update: _ => (), merge: (~base as _, ~local as _, ~remote) => remote},
    typedOn: None,
    saved: 0,
    changed: 0,
    held: 0,
    pending: false,
    quiet: None,
    cap: None,
    stops: [],
  })
  // A save whose uses name the row of a paste writes the row with the
  // section, in the same push: radif refuses a section whose uses name a
  // row it does not hold. The save waits for the row's size and bytes, and
  // each save after it waits its turn.
  let waiting = ref(0)
  let writing = ref(Promise.resolve())
  let storage: Section.storage = {
    sections: [port(first)],
    update: sections =>
      sections->Array.forEach(changed =>
        if changed.id == self.section.entity.id {
          let over = self.typedOn->Option.getOr(RadifStore.Section.record(self.section))
          self.typedOn = None
          let section = written(self.section, changed)
          let rows =
            images->Option.flatMap(images =>
              images.take(section.section.uses->Array.map(use => use.row))
            )
          switch (rows, waiting.contents) {
          | (None, 0) =>
            outcome(reply => client.edit(~over, RadifStore.Section.record(section), reply))
            ->Promise.thenResolve(() => self.saved = self.saved + 1)
            ->Promise.ignore
          | _ =>
            let over = copy(over)
            let record = copy(RadifStore.Section.record(section))
            waiting := waiting.contents + 1
            writing :=
              writing.contents
              ->Promise.then(async () => {
                let rows = await rows->Option.getOr(Promise.resolve([]))
                await outcome(reply => client.edit(~over, ~with=rows, record, reply))
                self.saved = self.saved + 1
              })
              ->Promise.catch(error => {
                Console.error2("the section was not written", error)
                Promise.resolve()
              })
              ->Promise.finally(() => waiting := waiting.contents - 1)
          }
        }
      ),
    merge,
  }
  self.storage = storage
  // The binding folds every answer onto the live record, own write or
  // other device, before any hook hears the delivery. The watch reads the
  // record's blocks, atoms and uses, so it runs on a fold that moved one of
  // them.
  let stopsLanding = Tilia.watch(
    () => port(self.section),
    section => {
      let held = TiliaEditor.View.typed(self.state).blocks->Array.length
      let changed = TiliaEditor.View.land(self.state, self.storage, section)
      self.changed = self.changed + changed->Array.length
      self.held = self.held + held
    },
  )
  // Typed text starts the pause and the cap; a save clears it. The first
  // unsaved change keeps a copy of the record it was typed on: the live
  // record moves with every fold.
  let stopsPausing = Tilia.watch(
    () => TiliaEditor.View.typed(self.state),
    typed =>
      if (
        typed.blocks->Array.length > 0 ||
        typed.atoms->Array.length > 0 ||
        typed.uses->Array.length > 0
      ) {
        if !self.pending {
          self.typedOn = Some(copy(RadifStore.Section.record(self.section)))
        }
        self.pending = true
        self.quiet->Option.forEach(clearTimeout)
        self.quiet = Some(setTimeout(() => flush(self), pause))
        if self.cap == None {
          self.cap = Some(setTimeout(() => flush(self), atMost))
        }
      },
  )
  // A save over an older record can end in a conflict, which leaves the
  // record as it stood while the view still holds the typed text. A new
  // conflict lands the record again, so the view shows it as it stands.
  let stopsConflicts = Tilia.watch(
    () => conflictsOf(binding, first.entity.id),
    conflicts => {
      let grew = conflicts->Array.length > self.state.conflicts->Array.length
      TiliaEditor.View.conflicts(self.state, conflicts)
      if grew {
        ignore(TiliaEditor.View.land(self.state, self.storage, port(self.section)))
      }
    },
  )
  self.stops = [stopsLanding, stopsPausing, stopsConflicts]
  self
}
