open EpureVitest
open Radif.Query
open! World
open Editor

// Steps for Uses.feature. Ben's client is a real one over a memory kv,
// against the `radif dev` that `server.mjs` starts, and his section opens
// through `Sections`, as the croquis opens it, once the first act comes. A
// table names an image as `r42`; the row takes the id radif mints. Ben's
// acts go through the view's state; nothing is rendered. Replacing an
// image is the use its widget writes. The record is the section as a
// second device of Ben's reads it once the save has landed.

type imageRow = {
  image: string,
  title: string,
  description: string,
  width: string,
  height: string,
}
type blockRow = {block: string, text: string}
type atomRow = {atom: string, format: string, value: string, uses?: string, placement?: string}
type useRow = {key: string, row: string}
type recordRow = {atom: string, format: string, value: string, placement: string}

given1("Ben's course {string}", async (on, title: string) => {
  let (client, binding) = await opens()
  on.test.onTestFinished(_ => client.close())
  let personal = await personalOf(client, binding)
  let course = RadifStore.Document.make(
    client.context,
    ~under=personal,
    ~document={extension: "course"},
    ~titled={title: title},
  )
  await outcome(reply => client.upsert([RadifStore.Document.record(course)], reply))

  // The images by the names the tables give them, and the section as the
  // tables give it, its uses naming images by those names.
  let images: dict<Radif.id> = Dict.make()
  let blocks: ref<array<Section.block>> = ref([])
  let atoms: ref<array<Section.atom>> = ref([])
  let uses: ref<array<Doc.use>> = ref([])
  let section: ref<option<Sections.t>> = ref(None)
  let savedAtAct = ref(0)

  let idOf = name =>
    switch images->Dict.get(name) {
    | Some(id) => id
    | None => raise(`the course holds no image ${name}`)
    }

  let opened = async () =>
    switch section.contents {
    | Some(opened) => opened
    | None =>
      let made = RadifStore.Section.make(
        client.context,
        ~under=course.entity.id,
        ~section=Sections.stored({
          id: "",
          blocks: blocks.contents,
          atoms: atoms.contents,
          uses: uses.contents->Array.map(((key, name)) => (key, idOf(name))),
        }),
        ~attached={parents: [{parent: course.entity.id, position: "a"}]},
      )
      await outcome(reply => client.upsert([RadifStore.Section.record(made)], reply))
      await until(() => synced(client))
      let read = () => binding.load(RadifStore.Section.one->at(made.entity.id))->loaded
      await until(() => read()->Option.isSome)
      switch read() {
      | Some(found) =>
        let opened = Sections.make(
          ~client,
          ~binding,
          ~rules=Dict.fromArray([("latex", latex)]),
          found,
        )
        section := Some(opened)
        opened
      | None => raise("Ben's client reads no section")
      }
    }

  let act = async (edit: Doc.t => Doc.t) => {
    let opened = await opened()
    savedAtAct := opened.saved
    TiliaEditor.View.act(opened.state, opened.storage, edit)
  }

  // The section as a second device reads it, once the record it pulls
  // holds what `ready` asks.
  let record = async (ready: RadifStore.Section.t => bool) => {
    let id = switch section.contents {
    | Some(opened) => opened.section.entity.id
    | None => raise("the course holds no section yet")
    }
    let (device, theirs) = await opens()
    on.test.onTestFinished(_ => device.close())
    let read = () => theirs.load(RadifStore.Section.one->at(id))->loaded
    await until(() => read()->Option.mapOr(false, ready))
    switch read() {
    | Some(found) => found
    | None => raise("the second device reads no section")
    }
  }

  on.step("its images", async (table: array<array<string>>) =>
    for index in 0 to toRecords(table)->Array.length - 1 {
      let row: imageRow = toRecords(table)->Array.getUnsafe(index)
      let image = RadifStore.Image.make(
        client.context,
        ~under=course.entity.id,
        ~document={extension: "png"},
        ~file={bytes: Images.blank},
        ~described={description: row.description},
        ~sized={
          width: Float.fromString(row.width)->Option.getOr(0.0),
          height: Float.fromString(row.height)->Option.getOr(0.0),
        },
        ~titled={title: row.title},
      )
      let bytes = await outcome(
        reply =>
          client.bytes(
            ~row=image.entity.id,
            blob([bytesOf(row.title)], {"type": "image/png"}),
            reply,
          ),
      )
      image.file = {bytes: bytes}
      await outcome(reply => client.upsert([RadifStore.Image.record(image)], reply))
      images->Dict.set(row.image, image.entity.id)
    }
  )
  let given = (table: array<array<string>>) =>
    blocks := toRecords(table)->Array.map((row: blockRow) => (row.block, row.text))
  on.step("its section {string}", (_: string, table: array<array<string>>) => given(table))
  on.step("its section {string} stored with a use of no atom", (
    _: string,
    table: array<array<string>>,
  ) => given(table))
  let atomsOf = (table: array<array<string>>) =>
    atoms :=
      toRecords(table)->Array.map((row: atomRow): Section.atom => {
        id: row.atom,
        format: row.format,
        value: valueOf(row.value),
        placement: placementOf(row.placement->Option.getOr("")),
      })
  on.step("its atoms", (table: array<array<string>>) => {
    atomsOf(table)
    uses :=
      toRecords(table)->Array.flatMap(
        (row: atomRow) =>
          pairsOf(row.uses->Option.getOr(""))->Array.map(
            ((slot, name)) => (row.atom ++ "." ++ slot, name),
          ),
      )
  })
  on.step("its stored atoms", (table: array<array<string>>) => atomsOf(table))
  on.step("its stored uses", (table: array<array<string>>) =>
    uses := toRecords(table)->Array.map((row: useRow) => (row.key, row.row))
  )

  on.step("Ben types {string} in block {string}", async (text: string, block: string) =>
    await act(doc => lined(doc, [(block, text)]))
  )
  on.step("Ben replaces the image of atom {string} with {string}", async (
    atom: string,
    name: string,
  ) => await act(doc => Edit.use(doc, ~key=atom ++ ".src", ~row=idOf(name))))
  on.step("the save goes out", async () => {
    let opened = await opened()
    await until(() => opened.saved > savedAtAct.contents)
    await until(() => synced(client))
    expect(opened.saved > savedAtAct.contents).toBe(true)
  })

  on.step("the record's atoms are", async (table: array<array<string>>) => {
    let expected =
      toRecords(table)->Array.map(
        (row: recordRow) => (
          row.atom,
          row.format,
          valueOf(row.value),
          ("placement", sorted(placementOf(row.placement))),
        ),
      )
    let shown = (found: RadifStore.Section.t) =>
      found.section.atoms->Array.map(
        atom => {
          let (format, value) = atom.value
          let placement = switch atom.placement {
          | (format, Object(placement)) => (format, sorted(placement))
          | (format, _) => (format, [])
          }
          (atom.id, format, value, placement)
        },
      )
    let found = await record(found => shown(found) == expected)
    expect(shown(found)).toEqual(expected)
  })
  on.step("the record's uses are", async (table: array<array<string>>) => {
    let expected = toRecords(table)->Array.map((row: useRow) => (row.key, idOf(row.row)))
    let shown = (found: RadifStore.Section.t) =>
      found.section.uses->Array.map(use => (use.slot, use.row))
    let found = await record(found => shown(found) == expected)
    expect(shown(found)).toEqual(expected)
  })
})
