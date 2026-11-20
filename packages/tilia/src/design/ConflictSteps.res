open EpureVitest
open Editor
open World

// Steps for Conflict.feature. The host gives the section, its conflicts
// and its merge; the view renders into jsdom, and the person's clicks go
// through it. Each version is the section with the table's rows over it,
// and the host's merge answers what the scenario's table says.

type conflictRow = {
  conflict: string,
  entry: string,
  id: string,
  before: string,
  @as("your edit") yours: string,
}
type mergeRow = {conflict: string, entry: string, id: string, merged: string}
type entryRow = {entry: string, id: string}
type orderRow = {entry: string, id: string, section: string}
type versionRow = {version: string, text: string}
type drawnRow = {version: string, @as("draws an image described as") description: string}

let absent = "—"

let whichOf = (label: string) =>
  switch label {
  | "Before" => "original"
  | "Your edit" => "local"
  | _ => panic(`A version is Before or Your edit, not ${label}`)
  }

// One version: the section with each row's value over its entry, an
// absent value removing it. A block's value is its line, an atom's its
// value as a string, and a use's its row. An atom keeps the section's
// format and placement, and is a formula when the section lacks it.
let versionOf = (section: Section.t, rows: array<conflictRow>, ~pick): Section.t =>
  rows->Array.reduce(section, (section, row) => {
    let text = pick(row)
    switch row.entry {
    | "block" =>
      let blocks = section.blocks->Array.filter(((id, _)) => id != row.id)
      let blocks = if text == absent {
        blocks
      } else {
        switch section.blocks->Array.findIndex(((id, _)) => id == row.id) {
        | -1 => blocks->Array.concat([(row.id, text)])
        | at => section.blocks->Array.with(at, (row.id, text))
        }
      }
      {...section, blocks}
    | "atom" =>
      let held = section.atoms->Array.find(atom => atom.id == row.id)
      let atoms = section.atoms->Array.filter(atom => atom.id != row.id)
      let atoms = if text == absent {
        atoms
      } else {
        let atom: Section.atom = {
          id: row.id,
          format: held->Option.mapOr("latex", atom => atom.format),
          value: String(text),
          placement: held->Option.mapOr(Dict.make(), atom => atom.placement),
        }
        switch section.atoms->Array.findIndex(atom => atom.id == row.id) {
        | -1 => atoms->Array.concat([atom])
        | at => section.atoms->Array.with(at, atom)
        }
      }
      {...section, atoms}
    | "use" =>
      let uses = section.uses->Array.filter(((key, _)) => key != row.id)
      let uses = if text == absent {
        uses
      } else {
        switch section.uses->Array.findIndex(((key, _)) => key == row.id) {
        | -1 => uses->Array.concat([(row.id, text)])
        | at => section.uses->Array.with(at, (row.id, text))
        }
      }
      {...section, uses}
    | entry => panic(`An entry is a block, an atom or a use, not ${entry}`)
    }
  })

given1("a section", (on, table: array<array<string>>) => {
  let given = ref(sectionOf(table))
  let records: dict<record> = Tilia.tilia(Dict.make())
  let rules = rules(~records, ~paned=ref(None))
  let rows: ref<array<conflictRow>> = ref([])
  let merges: ref<array<mergeRow>> = ref([])
  let done = ref(0)

  let received: ref<array<Section.t>> = ref([])
  let storage: Section.storage = {
    sections: [],
    update: sections => received := Array.concat(received.contents, sections),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }

  // The merge answers by the entry whose Your edit it is given, as the
  // table names it: a value, or "conflict".
  let answer = (~entry, ~id, merged) =>
    switch merges.contents->Array.find(row => row.entry == entry && row.id == id) {
    | Some({merged: "conflict"}) | None => Conflict.Conflict
    | Some(row) => Merged(Some(merged(row.merged)))
    }
  let mergeOver = (versions: array<Conflict.t>): Conflict.merge => {
    block: (~original as _, ~local, ~current as _) =>
      switch versions->Array.findMap(version =>
        version.local.blocks->Array.find(((_, line)) => Some(line) == local)
      ) {
      | Some((id, _)) => answer(~entry="block", ~id, text => text)
      | None => Conflict
      },
    atom: (~original as _, ~local, ~current as _) =>
      switch local {
      | Some(held) =>
        answer(~entry="atom", ~id=held.atom.id, value => {
          ...held,
          atom: {...held.atom, value: String(value)},
        })
      | None => Conflict
      },
  }

  let built: ref<option<(View.state, Dom.element)>> = ref(None)
  let ensure = () =>
    switch built.contents {
    | Some(done) => done
    | None =>
      let section = Storage.write(given.contents, ~id="s")
      let state = View.prepare(section, ~blocks=[{rules: rules}])
      View.load(state, given.contents)
      let numbers =
        rows.contents->Array.reduce([], (numbers, row) =>
          numbers->Array.includes(row.conflict) ? numbers : numbers->Array.concat([row.conflict])
        )
      let versions = numbers->Array.map((number): Conflict.t => {
        let mine = rows.contents->Array.filter(row => row.conflict == number)
        {
          original: versionOf(section, mine, ~pick=row => row.before),
          local: versionOf(section, mine, ~pick=row => row.yours),
        }
      })
      View.conflicts(state, versions)
      let merge = mergeOver(versions)
      let container = render(
        on,
        <View state storage merge onDone={() => done := done.contents + 1} />,
      )
      built := Some((state, container))
      (state, container)
    }

  let container = () => {
    let (_, container) = ensure()
    container
  }
  let find = (selector: string) => container()->querySelector(selector)->Nullable.toOption
  let found = (selector: string) =>
    switch find(selector) {
    | Some(element) => element
    | None => panic(`Nothing matches ${selector}`)
    }
  let all = (selector: string) => container()->querySelectorAll(selector)->elements
  let press = (element: Dom.element) =>
    act(() => element->dispatchEvent(mouseEvent("click", {"bubbles": true})))
  let down = (element: Dom.element) =>
    act(() => element->dispatchEvent(mouseEvent("mousedown", {"bubbles": true})))
  let attribute = (element, name) => element->getAttribute(name)->Nullable.toOption
  let panel = (kind, id) => found(`.versions[data-entry="${kind}:${id}"]`)
  let side = (kind, id, label) =>
    switch panel(kind, id)->querySelector(`[data-which="${whichOf(label)}"]`)->Nullable.toOption {
    | Some(element) => element
    | None => panic(`The versions of ${kind} ${id} have no ${label}`)
    }
  let versionAtom = (label, id) =>
    found(`[data-version="${whichOf(label)}"][data-version-ref="${id}"]`)
  let typed = () => {
    let (state, _) = ensure()
    View.typed(state)
  }
  let blocks = (table: array<array<string>>) =>
    toRecords(table)->Array.map((row: blockRow) => (row.block, row.text))

  on.step("its atoms", (table: array<array<string>>) =>
    given := {...given.contents, atoms: Storage.readAtoms(atomsOf(table)), uses: usesOf(table)}
  )
  on.step("the records", (table: array<array<string>>) => recordsOf(records, table))
  on.step("its conflicts", (table: array<array<string>>) => rows := toRecords(table))
  on.step("the host merges", (table: array<array<string>>) => merges := toRecords(table))

  on.step("the person clicks the conflict pill", () => press(found(".conflict-pill")))
  on.step("the person clicks the {string} version of atom {string}", (label: string, id: string) =>
    down(versionAtom(label, id))
  )
  on.step("the person presses {string} in the pane of the {string} version of atom {string}", (
    button: string,
    label: string,
    id: string,
  ) =>
    switch all(".pane .placement button")->Array.find(element => element->textContent == button) {
    | Some(element) => press(element)
    | None => panic(`The pane of the ${label} version of atom ${id} has no button ${button}`)
    }
  )
  on.step("the {string} version of atom {string} draws the exercise {string}", (
    label: string,
    id: string,
    text: string,
  ) => {
    let atom = versionAtom(label, id)
    expect((
      atom->querySelector(".exercise--editing")->Nullable.toOption->Option.isSome,
      atom->querySelector(".exercise__text")->Nullable.toOption->Option.map(textContent),
    )).toEqual((false, Some(text)))
  })
  on.step("the person presses merge on block {string}", (id: string) =>
    switch side("block", id, "Your edit")->querySelector(".versions__merge")->Nullable.toOption {
    | Some(button) => press(button)
    | None => panic(`Your edit of block ${id} has no merge button`)
    }
  )
  on.step("the person types {string}", (text: string) => {
    let (state, _) = ensure()
    let at = text->String.indexOf(caret)
    let plain = text->String.replace(caret, "")
    act(() => View.act(state, storage, doc => Edit.input(doc, ~text=plain, ~anchor=at, ~focus=at)))
  })
  on.step("the person presses next", () => press(found(".conflicts__next")))
  on.step("the person presses Done", () => press(found(".conflicts__done")))

  on.step("the section draws a conflict pill", () =>
    expect(find(".conflict-pill")->Option.isSome).toBe(true)
  )
  on.step("the section draws no conflict pill", () =>
    expect(find(".conflict-pill")->Option.isSome).toBe(false)
  )
  on.step("no entry shows versions", () => expect(all(".versions")->Array.length).toBe(0))
  on.step("the entries that show versions are", (table: array<array<string>>) =>
    expect(all(".versions")->Array.filterMap(element => element->attribute("data-entry"))).toEqual(
      toRecords(table)->Array.map((row: entryRow) => `${row.entry}:${row.id}`),
    )
  )
  on.step("block {string} shows above it", (id: string, table: array<array<string>>) =>
    toRecords(table)->Array.forEach(
      (row: versionRow) =>
        expect((
          row.version,
          side("block", id, row.version)
          ->querySelector(".versions__content")
          ->Nullable.toOption
          ->Option.map(textContent),
        )).toEqual((row.version, Some(row.text))),
    )
  )
  on.step("atom {string} shows above it", (id: string, table: array<array<string>>) =>
    toRecords(table)->Array.forEach(
      (row: drawnRow) =>
        expect((
          row.version,
          side("atom", id, row.version)->querySelector("img")->Nullable.toOption->Option.map(alt),
        )).toEqual((row.version, Some(row.description))),
    )
  )
  on.step("the versions above block {string} are not editable", (id: string) => {
    let element = panel("block", id)
    expect(element->attribute("contenteditable")).toEqual(Some("false"))
    expect(
      element
      ->querySelectorAll(`[contenteditable="true"], textarea, input`)
      ->elements
      ->Array.length,
    ).toBe(0)
  })
  on.step("the box holds {string}", (text: string) =>
    expect(found(".box textarea")->value).toBe(text)
  )
  on.step("the box is read-only", () => expect(found(".box textarea")->readOnly).toBe(true))
  on.step("the {string} version of atom {string} has an empty placement", (
    label: string,
    id: string,
  ) => {
    let (state, _) = ensure()
    let live = switch (state.conflicts->Array.get(state.at), whichOf(label)) {
    | (Some(shown), "original") => shown.original
    | (Some(shown), _) => shown.local
    | (None, _) => panic("No conflict shows")
    }
    switch live.atoms->Dict.get(id) {
    | Some(atom) => expect(atom.placement->Dict.keysToArray).toEqual([])
    | None => panic(`The ${label} version holds no atom ${id}`)
    }
  })
  on.step("the entries in order are", (table: array<array<string>>) =>
    expect(
      all(`.editor [id^="block-"], .editor [data-removed]`)->Array.map(
        element =>
          switch element->attribute("data-removed") {
          | Some(id) => ("block", id, "removed")
          | None =>
            let id = element->attribute("id")->Option.getOr("")->String.slice(~start=6)
            ("block", id, id)
          },
      ),
    ).toEqual(toRecords(table)->Array.map((row: orderRow) => (row.entry, row.id, row.section)))
  )
  on.step("the {string} version of block {string} shows a merge button", (
    label: string,
    id: string,
  ) =>
    expect(
      side("block", id, label)->querySelector(".versions__merge")->Nullable.toOption->Option.isSome,
    ).toBe(true)
  )
  on.step("the {string} version of block {string} shows no merge button", (
    label: string,
    id: string,
  ) =>
    expect(
      side("block", id, label)->querySelector(".versions__merge")->Nullable.toOption->Option.isSome,
    ).toBe(false)
  )
  on.step("the typed text is", (table: array<array<string>>) =>
    expect(typed().blocks).toEqual(blocks(table))
  )
  on.step("the typed text is empty", () => {
    let typed = typed()
    expect((typed.blocks, typed.atoms)).toEqual(([], []))
  })
  on.step("the port receives nothing", () => {
    ignore(ensure())
    expect(received.contents).toEqual([])
  })
  on.step("the section reads", (table: array<array<string>>) => {
    let (state, _) = ensure()
    expect(Storage.write(View.doc(state), ~id="s").blocks).toEqual(blocks(table))
  })
  on.step("block {string} says it equals {string}", (id: string, label: string) =>
    expect(
      panel("block", id)
      ->querySelector(".versions__current")
      ->Nullable.toOption
      ->Option.map(textContent),
    ).toEqual(Some("equals " ++ label))
  )
  on.step("the version {string} above block {string} says it equals {string}", (
    version: string,
    id: string,
    label: string,
  ) =>
    expect(
      side("block", id, version)
      ->querySelector(".versions__equals")
      ->Nullable.toOption
      ->Option.map(textContent),
    ).toEqual(Some("equals " ++ label))
  )
  on.step("the navigation reads {string}", (text: string) =>
    expect(found(".conflicts__at")->textContent).toBe(text)
  )
  on.step("the host is told the conflicts are done", () => expect(done.contents).toBe(1))
})
