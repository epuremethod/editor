// One section open in the editor, over a radif client: the section's
// record as the port's section, the rows of its pastes written with it,
// and the conflicts radif keeps. The editor's `Sync` holds the rest: the
// view's state, the save after a pause, the landing and the merge. The
// croquis and the scenarios both open a section through it.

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

// ── the merges ──────────────────────────────────────────────────────────

// Radif's word merge, as the editor's merge of a text and of a rule's data.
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

// The merge a merge button writes: the editor's, with radif's word merge
// for a block, so the button never merges what radif would not.
let merging = (~rules): TiliaEditor.Conflict.merge =>
  TiliaEditor.Conflict.offers(~blocks={rules: rules}, ~text=prose)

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
  /** The editor's part. Its version is the record as it stood. */
  sync: TiliaEditor.Sync.t<Radif.record>,
  state: TiliaEditor.View.state,
  storage: Section.storage,
  /** The live record the binding hands out: every fold lands on it. */
  section: RadifStore.Section.t,
  mutable saved: int,
  /** Blocks a delivery changed on screen. */
  mutable changed: int,
  /** Blocks a fold left alone because they had changed here since the
      last write. */
  mutable held: int,
  /** Stops the watches `make` set up. */
  mutable stops: array<unit => unit>,
}

// A save goes out one second after the first unsaved change.
let pause = 1_000

/** Whether text is typed that nothing wrote yet. */
let pending = (self: t) => self.sync.unsaved()

/** Writes the typed text now. */
let flush = (self: t) => self.sync.flush()

/** Closes the section: writes what was typed, then stops its watches and
    its pause. Nothing lands on it after. Its conflicts query is no longer
    observed, so the binding tears its channel down at its next eviction. */
let close = (self: t) => {
  self.sync.close()
  self.stops->Array.forEach(stop => stop())
  self.stops = []
}

/** Done: the typed text is written, then every conflict of the section
    leaves. */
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
  let opened = ref(None)
  let count = () => opened.contents->Option.forEach(self => self.saved = self.saved + 1)
  // A save whose uses name the row of a paste writes the row with the
  // section, in the same push: radif refuses a section whose uses name a
  // row it does not hold. The save waits for the row's size and bytes, and
  // each save after it waits its turn.
  let waiting = ref(0)
  let writing = ref(Promise.resolve())
  // A save writes over the record the text was typed on, so radif merges
  // what landed since.
  let onUpdate = (changed: Section.t, over: Radif.record) => {
    let section = written(first, changed)
    let rows =
      images->Option.flatMap(images => images.take(section.section.uses->Array.map(use => use.row)))
    switch (rows, waiting.contents) {
    | (None, 0) =>
      outcome(reply => client.edit(~over, RadifStore.Section.record(section), reply))
      ->Promise.thenResolve(count)
      ->Promise.ignore
    | _ =>
      let record = copy(RadifStore.Section.record(section))
      waiting := waiting.contents + 1
      writing :=
        writing.contents
        ->Promise.then(async () => {
          let rows = await rows->Option.getOr(Promise.resolve([]))
          await outcome(reply => client.edit(~over, ~with=rows, record, reply))
          count()
        })
        ->Promise.catch(error => {
          Console.error2("the section was not written", error)
          Promise.resolve()
        })
        ->Promise.finally(() => waiting := waiting.contents - 1)
    }
  }
  let sync = TiliaEditor.Sync.make(
    ~section=port(first),
    ~version=copy(RadifStore.Section.record(first)),
    ~onUpdate,
    ~pause,
    ~blocks=[{rules: rules}],
    ~text=prose,
  )
  let self = Tilia.tilia({
    client,
    binding,
    sync,
    state: sync.state,
    storage: sync.storage,
    section: first,
    saved: 0,
    changed: 0,
    held: 0,
    stops: [],
  })
  opened := Some(self)
  // The binding folds every answer onto the live record, own write or
  // other device, before any hook hears the delivery. The watch reads the
  // whole record, so it runs on every fold.
  let stopsLanding = Tilia.watch(
    () => copy(RadifStore.Section.record(self.section)),
    record => {
      let held = TiliaEditor.View.typed(sync.state).blocks->Array.length
      let changed = sync.land(port(self.section), record)
      self.changed = self.changed + changed->Array.length
      self.held = self.held + held
    },
  )
  let stopsConflicts = Tilia.watch(() => conflictsOf(binding, first.entity.id), sync.conflicts)
  self.stops = [stopsLanding, stopsConflicts]
  self
}
