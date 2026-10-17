open EpureVitest
open Radif.Query
open! World
open Editor

// Steps for Conflict.feature. Ben's client is a real one over a memory kv,
// against the `radif dev` that `server.mjs` starts, and his section opens
// through `Sections`, as the croquis opens it. Aisha's device is a second
// client: the merge reads no author, so it is one of Ben's, and what it
// writes reaches Ben through a real pull. Ben's acts go through the view's
// state; nothing is rendered. A merge button runs what the view's button
// runs: the layout of the conflict, the merge offered for the entry, and
// the merge act.

type blockRow = {block: string, text: string}
type atomRow = {atom: string, rule: string, source: string}
type conflictRow = {
  conflict: string,
  entry: string,
  id: string,
  before: string,
  @as("your edit") yours: string,
}
type entryRow = {conflict: string, before: string, @as("your edit") yours: string}

let math = TiliaEditor.Rule.make({
  param: TiliaEditor.Rule.raw,
  first: atom => atom,
  render: (atom, ~param as _, ~display as _) =>
    <span className="math"> {React.string(atom.text)} </span>,
})
let rules = Dict.fromArray([("math", math)])

let blocksOf = (table): array<Section.block> =>
  toRecords(table)->Array.map((row: blockRow) => (row.block, row.text))

let atomsOf = (table): array<Section.atom> =>
  toRecords(table)->Array.map((row: atomRow): Section.atom => {
    id: row.atom,
    text: row.rule ++ "\n" ++ row.source,
    param: Dict.make(),
  })

// The document with the given blocks' lines in place of theirs.
let lined = (doc: Doc.t, blocks: array<Section.block>): Doc.t => {
  let section = Storage.write(doc, ~id="")
  let next = Storage.read({
    ...section,
    blocks: section.blocks->Array.map(((id, line)) => (
      id,
      blocks->Array.find(((other, _)) => other == id)->Option.mapOr(line, ((_, line)) => line),
    )),
  })
  {...next, selection: None}
}

let sourceOf = (atom: Section.atom) => Storage.readAtom(atom.text).text

given1("Ben's course {string}", async (on, title: string) => {
  let memory = remembered()
  let opened = await opens(~memory)
  let (first, firstBinding) = opened
  let client = ref(first)
  let binding = ref(firstBinding)
  on.test.onTestFinished(_ => client.contents.close())
  let personal = await personalOf(first, firstBinding)
  let course = RadifStore.Document.make(
    first.context,
    ~under=personal,
    ~document={extension: "course"},
    ~titled={title: title},
  )
  await outcome(reply => first.upsert([RadifStore.Document.record(course)], reply))

  let blocks: ref<array<Section.block>> = ref([])
  let id = ref(None)
  let section: ref<option<Sections.t>> = ref(None)
  let offline = ref(false)

  let idOf = () =>
    switch id.contents {
    | Some(id) => id
    | None => raise("the course holds no section yet")
    }
  let ben = () =>
    switch section.contents {
    | Some(opened) => opened
    | None => raise("the course holds no section yet")
    }
  let record = () =>
    binding.contents.load(RadifStore.Section.one->at(idOf()))->loaded
  let opensSection = async () => {
    await until(() => record()->Option.isSome)
    switch record() {
    | Some(found) =>
      section := Some(Sections.make(~client=client.contents, ~binding=binding.contents, ~rules, found))
    | None => raise("Ben's client reads no section")
    }
  }

  let aisha = ref(None)
  let device = async () =>
    switch aisha.contents {
    | Some(opened) => opened
    | None =>
      let opened = await opens()
      let (device, _) = opened
      on.test.onTestFinished(_ => device.close())
      aisha := Some(opened)
      opened
    }

  // A row from Aisha waits for its atoms, the next step, and lands before
  // any other step.
  let landing: ref<option<array<Section.block>>> = ref(None)
  let land = async (atoms: option<array<Section.atom>>) =>
    switch landing.contents {
    | None => ()
    | Some(blocks) =>
      landing := None
      let (device, theirs) = await device()
      let read = () => theirs.load(RadifStore.Section.one->at(idOf()))->loaded
      await until(() => read()->Option.isSome)
      let row = switch read() {
      | Some(row) => row
      | None => raise("Aisha's device reads no section")
      }
      let current = Sections.port(row)
      let written = Sections.written(row, {...current, blocks, atoms: atoms->Option.getOr(current.atoms)})
      await outcome(reply => device.upsert([RadifStore.Section.record(written)], reply))
      await until(() => device.status() == Clear)
      let before = Sections.port(ben().section)
      if offline.contents {
        await client.contents.online()
      }
      await until(() => client.contents.status() == Clear && Sections.port(ben().section) != before)
      if offline.contents {
        client.contents.offline()
      }
    }
  let settled = async () => await land(None)

  let act = (edit: Doc.t => Doc.t) => {
    let opened = ben()
    TiliaEditor.View.act(opened.state, opened.storage, edit)
  }
  let saves = async () => {
    let opened = ben()
    let saved = opened.saved
    Sections.flush(opened)
    await until(() => opened.saved > saved)
  }
  let conflicts = () => ben().state.conflicts
  let rowsOf = (shown: TiliaEditor.View.shown, number) => {
    let {original, local} = shown.conflict
    let ids = TiliaEditor.Conflict.order(~current=local, ~versions=[original])
    let line = (section: Section.t, id) =>
      section.blocks
      ->Array.find(((other, _)) => other == id)
      ->Option.mapOr("—", ((_, line)) => line)
    let source = (section: Section.t, id) =>
      section.atoms->Array.find(atom => atom.id == id)->Option.mapOr("—", sourceOf)
    let atoms =
      Array.concat(original.atoms, local.atoms)
      ->Array.map(atom => atom.id)
      ->Array.reduce([], (ids, id) => ids->Array.includes(id) ? ids : ids->Array.concat([id]))
    Array.concat(
      ids->Array.map(id => (number, "block", id, line(original, id), line(local, id))),
      atoms->Array.map(id => (number, "atom", id, source(original, id), source(local, id))),
    )
  }
  let numbered = () =>
    conflicts()->Array.mapWithIndex((shown, at) => rowsOf(shown, Int.toString(at + 1)))->Array.flat

  on.step("its section {string}", (_: string, table: array<array<string>>) =>
    blocks := blocksOf(table)
  )
  on.step("its atoms", async (table: array<array<string>>) =>
    switch landing.contents {
    | Some(_) => await land(Some(atomsOf(table)))
    | None =>
      let made = RadifStore.Section.make(
        first.context,
        ~under=course.entity.id,
        ~section={
          blocks: blocks.contents->Array.map(((id, value)): Radif.entry<string> => {id, value}),
          atoms: atomsOf(table)->Array.map(({id, text, param}): Radif.placed<string> => {
            id,
            value: text,
            param,
          }),
        },
        ~attached={parents: [{id: course.entity.id, value: "a", param: Dict.make()}]},
      )
      await outcome(reply => first.upsert([RadifStore.Section.record(made)], reply))
      await until(() => first.status() == Clear)
      id := Some(made.entity.id)
      await opensSection()
    }
  )
  on.step("Ben is offline", async () => {
    await settled()
    offline := true
    client.contents.offline()
  })
  on.step("Ben saves blocks", async (table: array<array<string>>) => {
    await settled()
    act(doc => lined(doc, blocksOf(table)))
    await saves()
  })
  on.step("Ben edits atom {string} to read {string}", async (atom: string, text: string) => {
    await settled()
    act(doc => Edit.edit(doc, ~id=atom, ~text))
    await saves()
  })
  on.step("Ben types in block {string} {string}", async (block: string, text: string) => {
    await settled()
    act(doc => lined(doc, [(block, text)]))
  })
  on.step("a row from Aisha lands", async (table: array<array<string>>) => {
    await settled()
    landing := Some(blocksOf(table))
  })
  on.step("a row from Aisha lands before the save", async (table: array<array<string>>) => {
    await settled()
    expect(ben().pending).toBe(true)
    landing := Some(blocksOf(table))
  })
  on.step("Ben presses merge on block {string}", async (block: string) => {
    await settled()
    await until(() => conflicts()->Array.length > 0)
    let opened = ben()
    switch conflicts()->Array.get(opened.state.at) {
    | Some(shown) =>
      let current = Storage.write(TiliaEditor.View.doc(opened.state), ~id="")
      let offered =
        TiliaEditor.Conflict.layout(shown.conflict, ~current)
        ->Array.flatMap(place => place.entries)
        ->Array.find(entry =>
          TiliaEditor.Conflict.kindOf(entry) == "block" && TiliaEditor.Conflict.idOf(entry) == block
        )
        ->Option.flatMap(entry => TiliaEditor.Conflict.offered(Sections.merging, entry))
      switch offered {
      | Some(entry) => act(doc => TiliaEditor.Conflict.merged(doc, shown.conflict, entry))
      | None => raise(`radif's merge offers nothing for block ${block}`)
      }
    | None => raise("no conflict shows")
    }
  })
  on.step("Ben closes the section", async () => {
    await settled()
    Sections.close(ben())
  })
  on.step("Ben presses Done", async () => {
    await settled()
    await Sections.done(ben())
  })
  on.step("Ben opens the course again", async () => {
    await settled()
    client.contents.close()
    let (reopened, rebound) = await opens(~memory)
    client := reopened
    binding := rebound
    if offline.contents {
      reopened.offline()
    }
    await opensSection()
  })

  on.step("the section is conflicted", async () => {
    await settled()
    await until(() => conflicts()->Array.length > 0)
    expect(conflicts()->Array.length > 0).toBe(true)
  })
  on.step("the section is not conflicted", async () => {
    await settled()
    await until(() =>
      switch binding.contents.conflicts(RadifStore.Section.klass, Some(idOf())) {
      | Radif.Loaded(_) | Radif.NoData(_) => true
      | _ => false
      }
    )
    expect(conflicts()->Array.length).toBe(0)
  })
  on.step("the editor shows", async (table: array<array<string>>) => {
    await settled()
    let shown = () => Storage.write(TiliaEditor.View.doc(ben().state), ~id="").blocks
    await until(() => shown() == blocksOf(table))
    expect(shown()).toEqual(blocksOf(table))
  })
  on.step("the editor's conflicts are", async (table: array<array<string>>) => {
    await settled()
    let expected =
      toRecords(table)->Array.map((row: conflictRow) => (
        row.conflict,
        row.entry,
        row.id,
        row.before,
        row.yours,
      ))
    await until(() => numbered() == expected)
    expect(numbered()).toEqual(expected)
  })
  let on_ = (kind, id, table) => {
    let expected =
      toRecords(table)->Array.map((row: entryRow) => (row.conflict, row.before, row.yours))
    let actual = () =>
      numbered()
      ->Array.filter(((_, entry, other, _, _)) => entry == kind && other == id)
      ->Array.map(((number, _, _, before, yours)) => (number, before, yours))
    (expected, actual)
  }
  on.step("the editor's conflicts on block {string} are", async (block: string, table: array<array<string>>) => {
    await settled()
    let (expected, actual) = on_("block", block, table)
    await until(() => actual() == expected)
    expect(actual()).toEqual(expected)
  })
  on.step("the editor's conflicts on atom {string} are", async (atom: string, table: array<array<string>>) => {
    await settled()
    let (expected, actual) = on_("atom", atom, table)
    await until(() => actual() == expected)
    expect(actual()).toEqual(expected)
  })
})
