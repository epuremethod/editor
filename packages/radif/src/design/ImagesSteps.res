open EpureVitest
open RadifDb.App
open RadifDb.Wire
open Radif.Query
open! World

// Steps for Images.feature. Ben's clients are real ones over a memory kv,
// memory blobs and a memory cache, against the `radif dev` that `server.mjs` starts. Each
// scenario makes its own course, with one section open through
// `Sections`, as the croquis opens it: a paste goes into it as the view's
// paste does. "Another device" is a second client of
// Ben's: what it writes reaches the first through a real pull. The first
// client's network wraps the platform's, and can hold the reads of an
// object until its bytes arrive. "Draws" renders the image rule's renderer
// to markup and reads it.

@new
external file: (array<Uint8Array.t>, string, {"type": string}) => TiliaEditor.Browser.file = "File"
@module("react-dom/server")
external markup: React.element => string = "renderToStaticMarkup"

// Ben's device as the course sees it now. Opening the course again
// replaces each part.
type ben = {
  mutable client: Client.t,
  mutable binding: RadifTilia.t,
  mutable images: Images.t,
  mutable network: network,
}

let image = (binding: RadifTilia.t, id) => binding.load(RadifStore.Image.one->withDrafts->at(id))

// The row an atom shows in the slot `src`, or the empty id.
let src = (atom: TiliaEditor.Rule.atom) => TiliaEditor.Rule.use(atom, "src")->Option.getOr("")

// The row a paste answers in a slot.
let usedBy = (pasted: TiliaEditor.View.pasted, slot) =>
  pasted.uses->Array.find(((name, _)) => name == slot)->Option.map(((_, row)) => row)

given1("Ben's course {string}", async (on, title: string) => {
  let network = networked()
  let memory = remembered()
  let (client, binding) = await opens(~network=network.network, ~memory)
  on.test.onTestFinished(_ => client.close())
  let personal = await personalOf(client, binding)
  let course = RadifStore.Document.make(
    client.context,
    ~under=personal,
    ~document={extension: "course"},
    ~titled={title: title},
  )
  await outcome(reply => client.upsert([RadifStore.Document.record(course)], reply))
  let document = course.entity.id

  // The size each pasted file decodes to, by its name.
  let sizes: dict<(int, int)> = Dict.make()
  let imagesOf = (client, binding) =>
    Images.make(~client, ~binding, ~document, ~measure=pasted =>
      Promise.resolve(
        sizes
        ->Dict.get((Obj.magic(pasted): {"name": string})["name"])
        ->Option.getOr((0, 0)),
      )
    )
  let ben = {client, binding, images: imagesOf(client, binding), network}

  let line = "An open cover of the unit interval:"
  let made = RadifStore.Section.make(
    client.context,
    ~under=document,
    ~section={blocks: [{id: "a", text: line}], atoms: [], uses: []},
    ~attached={parents: [{parent: document, position: "a"}]},
  )
  await outcome(reply => client.upsert([RadifStore.Section.record(made)], reply))
  await until(() => synced(client))
  let read = () => binding.load(RadifStore.Section.one->at(made.entity.id))->loaded
  await until(() => read()->Option.isSome)
  let section = switch read() {
  | Some(found) => Sections.make(~client, ~binding, ~rules=Dict.make(), ~images=ben.images, found)
  | None => raise("Ben's client reads no section")
  }
  on.test.onTestFinished(_ => Sections.close(section))

  // The atom a scenario follows, its live atom, and what the paste answered.
  let atom: ref<option<TiliaEditor.Rule.atom>> = ref(None)
  let live: ref<option<{"value": TiliaEditor.Image.t}>> = ref(None)
  let answered: ref<option<option<TiliaEditor.View.pasted>>> = ref(None)
  let pushedBefore = ref(0)

  // Ben's other device, and the rows it makes, by the name a scenario
  // gives them.
  let other: ref<option<(Client.t, RadifTilia.t)>> = ref(None)
  let rows: dict<RadifStore.Image.t> = Dict.make()
  // The other device writes under the course, so it waits until a pull
  // has brought the course.
  let otherDevice = async () =>
    switch other.contents {
    | Some(opened) => opened
    | None =>
      let opened = await opens()
      let (device, theirs) = opened
      on.test.onTestFinished(_ => device.close())
      await until(() => theirs.load(RadifStore.Document.one->at(document))->loaded->Option.isSome)
      other := Some(opened)
      opened
    }

  let follow = (~slot="src", id: string) => {
    let followed: TiliaEditor.Rule.atom = Tilia.tilia({
      TiliaEditor.Rule.id: "f2",
      format: "image",
      value: String(""),
      placement: Dict.make(),
      uses: Dict.fromArray([(`f2.${slot}`, id)]),
    })
    let {loader} = ben.images
    let held = Tilia.tilia({
      "value": Tilia.source(TiliaEditor.Image.rule(~loader).first(followed, ""), (previous, set) =>
        loader(followed, "", previous, set)
      ),
    })
    let _ = Tilia.observe(() => ignore(held["value"]))
    atom := Some(followed)
    live := Some(held)
  }
  let followed = () =>
    switch atom.contents {
    | Some(atom) => atom
    | None => raise("no atom names an image yet")
    }
  let value = () =>
    switch live.contents {
    | Some(held) => held["value"]
    | None => raise("no atom names an image yet")
    }
  let drawn = () =>
    markup(
      TiliaEditor.Image.render(
        value(),
        ~value="",
        ~placement=TiliaEditor.Placement.none,
        ~display=false,
      ),
    )
  let source = () =>
    switch drawn()->String.match(/<img[^>]* src="([^"]*)"/) {
    | Some([_, Some(src)]) => Some(src)
    | _ => None
    }
  let pastedUrl = () => ben.images.pasted->Dict.get(src(followed()))
  let idOf = name =>
    switch rows->Dict.get(name) {
    | Some(row) => row.entity.id
    | None => raise(`no row is named ${name}`)
    }
  let named = name => {
    let row = rows->Dict.get(name)
    switch (row, atom.contents) {
    | (Some(row), Some(atom)) if src(atom) == row.entity.id => ()
    | _ => raise(`the atom's use "src" does not name ${name}`)
    }
  }
  let imagesOfCourse = () =>
    ben.binding.load(Radif.under(RadifStore.Image.klass)(document))->loaded->Option.getOr([])
  let pastedId = () =>
    answered.contents->Option.flatMap(answer => answer)->Option.flatMap(usedBy(_, "src"))
  let pastedRow = () => pastedId()->Option.flatMap(id => image(ben.binding, id)->loaded)

  on.step("Ben is offline", () => ben.client.offline())

  on.step("Ben pastes the image {string} of {number} × {number} pixels", (
    name: string,
    width: int,
    height: int,
  ) => {
    sizes->Dict.set(name, (width, height))
    pushedBefore := ben.network.pushes
    let answer = ben.images.paste(file([bytesOf(name)], name, {"type": "image/png"}))
    answered := Some(answer)
    answer->Option.forEach(
      ({format, value, uses}) => {
        let caret: Editor.Doc.point = {block: "a", offset: line->String.length}
        TiliaEditor.View.act(
          section.state,
          section.storage,
          doc =>
            doc
            ->Editor.Edit.select(~anchor=caret, ~focus=caret)
            ->Editor.Edit.embed(~atom="f2", ~block="b", ~format, ~value, ~uses),
        )
      },
    )
    answer->Option.flatMap(usedBy(_, "src"))->Option.forEach(id => follow(id))
  })
  on.step("Ben pastes the file {string}", (name: string) => {
    pushedBefore := ben.network.pushes
    answered := Some(ben.images.paste(file([bytesOf(name)], name, {"type": "text/plain"})))
  })
  on.step("the push lands", async () => {
    await until(() => ben.network.landed > pushedBefore.contents && pastedRow()->Option.isSome)
    await until(
      () =>
        switch value() {
        | Ready(_) => true
        | _ => false
        },
    )
  })
  on.step("every read has answered", async () =>
    await until(() => pastedId()->Option.isNone || pastedRow()->Option.isSome)
  )
  on.step("the image leaves the section", () => ben.images.leave(followed()))

  on.step("half of its bytes are sent", async () => {
    ben.network.sendingHalf = true
    await until(() => ben.network.parked->Array.length > 0)
  })
  on.step("every byte is sent and the push is in flight", async () => {
    ben.network.holdingPushes = true
    await until(() => ben.network.parked->Array.length > 0)
  })
  on.step("the bucket refuses the first part", async () => {
    ben.network.refusing = true
    await until(() => ben.network.holdingParts)
  })
  on.step("Ben opens the course again", async () => {
    let text = src(followed())
    // The save writes the pasted row only once the file is hashed and
    // encrypted. A client closed before that loses the row, as a real
    // reload would.
    await until(() => pastedRow()->Option.isSome)
    Sections.close(section)
    ben.client.close()
    let network = networked()
    network.holdingParts = true
    let (client, binding) = await opens(~network=network.network, ~memory)
    on.test.onTestFinished(_ => client.close())
    client.offline()
    ben.client = client
    ben.binding = binding
    ben.images = imagesOf(client, binding)
    ben.network = network
    follow(text)
  })

  on.step("an atom's use {string} names the row {string} that no pull has brought", async (
    slot: string,
    name: string,
  ) => {
    let (device, _) = await otherDevice()
    rows->Dict.set(
      name,
      RadifStore.Image.make(
        device.context,
        ~under=document,
        ~document={extension: "png"},
        ~file={bytes: {object: "", key: "", digest: "", size: 0.0, media: ""}},
        ~described={description: "Two of the intervals cover [0, 1]."},
        ~sized={width: 0.0, height: 0.0},
        ~titled={title: name},
      ),
    )
    ben.client.offline()
    follow(~slot, idOf(name))
  })
  on.step("an atom's use {string} names the row {string}", async (slot: string, name: string) => {
    let (device, _) = await otherDevice()
    rows->Dict.set(
      name,
      RadifStore.Image.make(
        device.context,
        ~under=document,
        ~document={extension: "png"},
        ~file={bytes: {object: "", key: "", digest: "", size: 0.0, media: ""}},
        ~described={description: "Two of the intervals cover [0, 1]."},
        ~sized={width: 0.0, height: 0.0},
        ~titled={title: name},
      ),
    )
    ben.network.holding = true
    follow(~slot, idOf(name))
  })
  on.step("the pull answers that {string} does not exist", async (name: string) => {
    named(name)
    await until(
      () =>
        switch value() {
        | Missing(_) => true
        | _ => false
        },
    )
  })

  let brings = async (~draft, name: string, title: string, width: int, height: int) => {
    named(name)
    let (device, _) = await otherDevice()
    let row = switch rows->Dict.get(name) {
    | Some(row) => row
    | None => raise(`no row is named ${name}`)
    }
    let bytes = await outcome(reply =>
      device.bytes(~row=row.entity.id, blob([bytesOf(title)], {"type": "image/png"}), reply)
    )
    row.file = {bytes: bytes}
    row.titled = {title: title}
    row.sized = {width: Int.toFloat(width), height: Int.toFloat(height)}
    if draft {
      row.draft = Some({by: [device.context.author], state: "draft"})
    }
    await outcome(reply => device.upsert([RadifStore.Image.record(row)], reply))
    await until(() => synced(device))
    await until(() => drawn()->String.includes("aspect-ratio") || source()->Option.isSome)
  }
  on.step("a pull brings the image {string} titled {string} of {number} × {number} pixels", async (
    name: string,
    title: string,
    width: int,
    height: int,
  ) => await brings(~draft=false, name, title, width, height))
  on.step(
    "a pull brings the image draft {string} titled {string} of {number} × {number} pixels",
    async (name: string, title: string, width: int, height: int) =>
      await brings(~draft=true, name, title, width, height),
  )
  on.step("half of its bytes arrive", async () => {
    ben.network.holding = false
    ben.network.halving = true
    let held = ben.network.held
    ben.network.held = []
    held->Array.forEach(release => release())
    await until(() => ben.network.held->Array.length > 0)
  })
  on.step("its bytes arrive", async () => {
    ben.network.halving = false
    ben.network.holding = false
    let held = ben.network.held
    ben.network.held = []
    held->Array.forEach(release => release())
    await until(
      () =>
        switch value() {
        | Ready(_) => true
        | _ => false
        },
    )
  })

  on.step("the paste answers an atom of format {string}", (format: string) =>
    expect(
      answered.contents->Option.flatMap(answer => answer)->Option.map(({format}) => format),
    ).toEqual(Some(format))
  )
  on.step("its use {string} is the id of a new row of Image", async (slot: string) => {
    await until(() => pastedRow()->Option.isSome)
    let used = answered.contents->Option.flatMap(answer => answer)->Option.flatMap(usedBy(_, slot))
    expect(used->Option.isSome).toBe(true)
    expect(pastedRow()->Option.map(row => row.entity.id)).toEqual(used)
  })
  on.step("the course holds an image described {string}", async (description: string) => {
    let row = RadifStore.Image.make(
      ben.client.context,
      ~under=document,
      ~document={extension: "png"},
      ~file={bytes: Images.blank},
      ~described={description: description},
      ~sized={width: 800.0, height: 400.0},
      ~titled={title: "cover.png"},
    )
    let cover = blob([bytesOf("cover.png")], {"type": "image/png"})
    let bytes = await outcome(reply => ben.client.bytes(~row=row.entity.id, cover, reply))
    row.file = {bytes: bytes}
    await outcome(reply => ben.client.upsert([RadifStore.Image.record(row)], reply))
    await until(
      () => imagesOfCourse()->Array.some(image => image.described.description == description),
    )
  })
  on.step("the course holds a standing image", async (table: array<array<string>>) => {
    await until(() => pastedRow()->Option.isSome)
    let shown =
      pastedRow()->Option.map(
        row => (
          row.draft->Option.isNone,
          row.titled.title,
          row.described.description,
          Float.toString(row.sized.width),
          Float.toString(row.sized.height),
        ),
      )
    let wanted =
      toRecords(table)->Array.map(
        (row: {"title": string, "description": string, "width": string, "height": string}) => (
          true,
          row["title"],
          row["description"],
          row["width"],
          row["height"],
        ),
      )
    expect(shown).toEqual(wanted->Array.get(0))
  })
  on.step("one push carries the section and the pasted image", async () => {
    let id = section.section.entity.id
    let since = () => ben.network.carried->Array.slice(~start=pushedBefore.contents)
    await until(() => since()->Array.some(rows => rows->Array.includes(id)))
    let first = since()->Array.find(rows => rows->Array.includes(id))
    let pasted = pastedId()->Option.getOr("")
    expect(first->Option.map(rows => rows->Array.includes(pasted))).toEqual(Some(true))
  })
  on.step("the pasted image has no parents", async () => {
    await until(() => pastedRow()->Option.isSome)
    expect(pastedRow()->Option.map(row => row.attached)).toEqual(Some(None))
  })
  on.step("the pasted image names bytes the device holds", async () => {
    await until(() => pastedRow()->Option.isSome)
    switch pastedRow() {
    | Some(row) =>
      let read = await found(reply => ben.client.blob(row.file.bytes, reply))
      let bytes = switch read {
      | Some(read) => Some(Blobs.ofBuffer(await read->Blobs.buffer))
      | None => None
      }
      expect(bytes).toEqual(Some(bytesOf("cover.png")))
    | None => raise("the course holds no pasted image")
    }
  })
  on.step("nothing was pushed", async () => {
    await settle(100)
    expect(ben.network.pushes).toBe(pushedBefore.contents)
  })
  on.step("the paste answers nothing", () => expect(answered.contents).toEqual(Some(None)))
  on.step("the course holds no image", async () => {
    await settle(100)
    expect(imagesOfCourse()).toEqual([])
  })

  on.step("before any read answers, the image draws the pasted file", () => {
    expect(pastedUrl()->Option.isSome).toBe(true)
    expect(source()).toEqual(pastedUrl())
  })
  on.step("the image draws the pasted file", () => {
    expect(pastedUrl()->Option.isSome).toBe(true)
    expect(source()).toEqual(pastedUrl())
  })
  on.step("the image is ready", () =>
    expect(
      switch value() {
      | Ready(_) => true
      | _ => false
      },
    ).toBe(true)
  )
  on.step("the pasted file is released", () =>
    expect(ben.images.pasted->Dict.get(src(followed()))).toEqual(None)
  )
  on.step("the image {string} draws a placeholder", (name: string) => {
    named(name)
    expect(drawn()->String.includes("image__placeholder")).toBe(true)
    expect(source()).toEqual(None)
  })
  on.step("the image {string} says it is not available", (name: string) => {
    named(name)
    expect(drawn()->String.includes("image__missing")).toBe(true)
  })
  on.step("the image {string} draws a placeholder of {number} × {number}", (
    name: string,
    width: int,
    height: int,
  ) => {
    named(name)
    expect(drawn()->String.includes("image__placeholder")).toBe(true)
    expect(
      drawn()->String.includes(`aspect-ratio:${Int.toString(width)} / ${Int.toString(height)}`),
    ).toBe(true)
    expect(source()).toEqual(None)
  })
  let shows = async (part, text) => {
    await until(() => drawn()->String.includes(part) && drawn()->String.includes(text))
    expect(drawn()->String.includes(part)).toBe(true)
    expect(drawn()->String.includes(text)).toBe(true)
  }
  on.step("the image shows its upload waiting for the network", async () =>
    await shows("image__upload", "Waiting for the network")
  )
  on.step("the image shows its upload at {number}%", async (share: int) =>
    await shows("image__upload", `Uploading ${Int.toString(share)}%`)
  )
  on.step("the image shows its upload saving", async () => await shows("image__upload", "Saving"))
  on.step("the image shows its upload trying again", async () =>
    await shows("image__upload", "Trying again")
  )
  on.step("the image shows no upload", () =>
    expect(drawn()->String.includes("image__upload")).toBe(false)
  )
  on.step("the image {string} shows no upload", (name: string) => {
    named(name)
    expect(drawn()->String.includes("image__upload")).toBe(false)
  })
  on.step("the image {string} shows its download at {number}%", async (
    name: string,
    share: int,
  ) => {
    named(name)
    await shows("image__download", `${Int.toString(share)}%`)
  })
  on.step("the image draws the kept file", async () => {
    await until(() => source()->Option.isSome)
    expect(source()->Option.map(src => src->String.startsWith("blob:"))).toEqual(Some(true))
    expect(ben.network.reads).toBe(0)
  })
  on.step("the image {string} draws the stored bytes", (name: string) => {
    named(name)
    let src = source()
    expect(src->Option.map(src => src->String.startsWith("blob:"))).toEqual(Some(true))
    expect(src == pastedUrl()).toBe(false)
  })
})
