open EpureVitest
open Editor
open World

// Steps for Atoms.feature. The view renders into jsdom, and the acts go
// through it.

// The typed text as a table shows it: each atom that differs from the row,
// by itself or by one of its uses, as it stands, with all of its uses.
let typedAtoms = (typed: Section.t, ~shown: Section.t) => {
  let ids =
    typed.atoms
    ->Array.map(atom => atom.id)
    ->Array.concat(typed.uses->Array.map(((key, _)) => key->String.split(".")->Array.getUnsafe(0)))
    ->Array.reduce([], (ids, id) => ids->Array.includes(id) ? ids : ids->Array.concat([id]))
  let atoms = shown.atoms->Array.filter(atom => ids->Array.includes(atom.id))
  let uses =
    shown.uses->Array.filter(((key, _)) => ids->Array.some(id => key->String.startsWith(id ++ ".")))
  (atoms, uses)
}

given1("a section", (on, table: array<array<string>>) => {
  let given = ref(sectionOf(table))
  let givenAtoms: ref<array<Section.atom>> = ref([])
  let givenUses: ref<array<Doc.use>> = ref([])
  let records: dict<record> = Tilia.tilia(Dict.make())
  let runs: array<run> = []

  let opened: ref<option<(Rule.change<string> => unit, unit => unit)>> = ref(None)
  let lives: dict<string> = Dict.make()
  let rules = rules(~records, ~runs, ~opened, ~lives)

  let received: ref<array<Section.t>> = ref([])
  let storage: Section.storage = {
    sections: [],
    update: sections => received := Array.concat(received.contents, sections),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }

  let built: ref<option<(View.state, Dom.element)>> = ref(None)
  let before: dict<unknown> = Dict.make()

  let ensure = () =>
    switch built.contents {
    | Some(done) => done
    | None =>
      let row = Storage.write(given.contents, ~id="s")
      let state = View.prepare(row, ~rules)
      View.load(state, given.contents)
      let container = render(on, <View state storage />)
      let live = state.live
      before->Dict.set("atoms", Obj.magic(live.atoms))
      before->Dict.set("live", Obj.magic(live.live))
      live.atoms
      ->Dict.toArray
      ->Array.forEach(((id, atom)) => {
        before->Dict.set("atom " ++ id, Obj.magic(atom))
        before->Dict.set("placement " ++ id, Obj.magic(atom.placement))
        before->Dict.set("live " ++ id, Obj.magic(live.live->Dict.get(id)))
      })
      built := Some((state, container))
      (state, container)
    }

  // A landed row waits for its atoms, the next step, and lands with none
  // when no atoms follow.
  let landing: ref<option<array<Section.block>>> = ref(None)
  let land = (atoms: array<Section.atom>, uses: array<Doc.use>) =>
    landing.contents->Option.forEach(blocks => {
      landing := None
      let (state, _) = ensure()
      act(() => ignore(View.land(state, storage, {id: "s", blocks, atoms, uses})))
    })
  let settled = () => {
    land([], [])
    ensure()
  }

  let apply = (edit: Doc.t => Doc.t) => {
    let (state, _) = settled()
    act(() => View.act(state, storage, edit))
  }
  let doc = () => {
    let (state, _) = settled()
    state.live.typed.doc
  }
  let drawn = (id: string) => {
    let (_, container) = settled()
    switch container->querySelector(`[data-ref="${id}"]`)->Nullable.toOption {
    | Some(element) => element
    | None => panic(`No atom ${id} is drawn`)
    }
  }
  let click = (id: string) => {
    let atom = drawn(id)
    act(() => atom->dispatchEvent(mouseEvent("mousedown", {"bubbles": true})))
  }
  let editorOf = (id: string) => {
    let (state, _) = settled()
    if state.editor != Some(id) {
      click(id)
    }
    switch opened.contents {
    | Some(callbacks) => callbacks
    | None => panic(`The editor of atom ${id} did not open`)
    }
  }
  let widgetOf = (id: string) => {
    ignore(editorOf(id))
    let (_, container) = settled()
    switch container->querySelector(".placement")->Nullable.toOption {
    | Some(widget) => widget
    | None => panic(`The editor of atom ${id} draws no widget`)
    }
  }
  let atomOf = (id: string) => {
    let (state, _) = settled()
    switch state.live.atoms->Dict.get(id) {
    | Some(atom) => atom
    | None => panic(`No atom ${id}`)
    }
  }
  let same = (key: string, now: unknown) =>
    switch before->Dict.get(key) {
    | Some(was) => expect(now === was).toBe(true)
    | None => panic(`Nothing was held as ${key} before the first act`)
    }

  on.step("its atoms", (table: array<array<string>>) =>
    switch landing.contents {
    | Some(_) => land(atomsOf(table), usesOf(table))
    | None =>
      givenAtoms := atomsOf(table)
      givenUses := usesOf(table)
      given := {
          ...given.contents,
          atoms: Storage.readAtoms(givenAtoms.contents),
          uses: givenUses.contents,
        }
    }
  )
  on.step("the records", (table: array<array<string>>) => recordsOf(records, table))

  on.step("the person clicks atom {string}", (id: string) => click(id))
  on.step("the person types {string}", (text: string) => {
    let at = text->String.indexOf(caret)
    let plain = text->String.replace(caret, "")
    apply(doc => Edit.input(doc, ~text=plain, ~anchor=at, ~focus=at))
  })
  on.step("the person edits atom {string} to read {string}", (id: string, text: string) =>
    apply(doc => Edit.edit(doc, ~id, ~text))
  )
  on.step("the person places atom {string} at {string}", (id: string, placement: string) =>
    apply(doc => Edit.place(doc, ~id, ~placement=placementOf(placement)))
  )
  on.step("a row lands", (table: array<array<string>>) => {
    ignore(ensure())
    landing := Some(blocksOf(table))
  })
  on.step("the bytes of record {string} arrive", (id: string) => {
    ignore(settled())
    switch records->Dict.get(id) {
    | Some(found) => act(() => found.bytes = "device")
    | None => panic(`No record ${id}`)
    }
  })
  on.step("the editor of atom {string} changes its placement to {string}", (
    id: string,
    placement: string,
  ) => {
    let (onChange, _) = editorOf(id)
    act(() => onChange({placement: Placement.read(placementOf(placement))}))
  })
  on.step("the editor of atom {string} writes its use {string} as {string}", (
    id: string,
    slot: string,
    row: string,
  ) => {
    let (onChange, _) = editorOf(id)
    act(() => onChange({uses: Dict.fromArray([(`${id}.${slot}`, row)])}))
  })
  on.step("the section is saved", () => {
    let (state, _) = settled()
    act(() => View.save(state, storage))
  })
  on.step("the person presses {string} in the editor of atom {string}", (
    label: string,
    id: string,
  ) =>
    switch widgetOf(id)
    ->querySelectorAll("button")
    ->elements
    ->Array.find(button => button->textContent == label) {
    | Some(button) => act(() => button->dispatchEvent(mouseEvent("click", {"bubbles": true})))
    | None => panic(`The editor of atom ${id} has no button ${label}`)
    }
  )
  on.step("the person replaces the image of atom {string} with the file {string}", (
    id: string,
    title: string,
  ) =>
    switch widgetOf(id)->querySelector(`input[type="file"]`)->Nullable.toOption {
    | Some(input) =>
      input->defineFiles({"value": [file([], title)]})
      act(() => input->dispatchEvent(event("change", {"bubbles": true})))
    | None => panic(`The editor of atom ${id} cannot replace its image`)
    }
  )
  on.step("the editor of atom {string} closes", (id: string) => {
    let (_, onClose) = editorOf(id)
    act(onClose)
  })

  // The field of an atom open in place, where the person types.
  let fieldOf = (id: string) =>
    switch drawn(id)->querySelector(".exercise__field")->Nullable.toOption {
    | Some(field) => field
    | None => panic(`Atom ${id} draws no field in place`)
    }
  let pressed = ref(None)
  on.step("the person presses {string} in the field of atom {string}", (
    key: string,
    id: string,
  ) => {
    let field = fieldOf(id)
    act(
      () =>
        field->dispatchEvent(
          keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
        ),
    )
  })
  on.step("the person presses {string} at the start of the field of atom {string}", (
    key: string,
    id: string,
  ) => {
    let field = fieldOf(id)
    field->setSelectionRange(0)
    act(
      () =>
        field->dispatchEvent(
          keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
        ),
    )
    act(
      () =>
        field->dispatchEvent(
          inputEvent(
            "beforeinput",
            {
              "inputType": "deleteContentBackward",
              "data": Nullable.null,
              "bubbles": true,
              "cancelable": true,
            },
          ),
        ),
    )
  })
  on.step("the person presses the mouse in block {string}", (block: string) => {
    let (_, container) = settled()
    switch container->querySelector(`#block-${block}`)->Nullable.toOption {
    | Some(element) =>
      act(
        () =>
          element->dispatchEvent(
            cancelableMouseEvent("mousedown", {"bubbles": true, "cancelable": true}),
          ),
      )
    | None => panic(`No block ${block} is drawn`)
    }
  })
  on.step("the person presses the mouse in the field of atom {string}", (id: string) => {
    let down = cancelableMouseEvent("mousedown", {"bubbles": true, "cancelable": true})
    let field = fieldOf(id)
    act(() => field->dispatchEvent(down))
    pressed := Some(down)
  })
  on.step("the mouse down was not prevented", () =>
    expect(pressed.contents->Option.map(defaultPrevented)).toEqual(Some(false))
  )
  on.step("the person types {string} in the field of atom {string}", (text: string, id: string) => {
    let field = fieldOf(id)
    act(
      () =>
        field->dispatchEvent(
          inputEvent(
            "beforeinput",
            {
              "inputType": "insertText",
              "data": Nullable.make(text),
              "bubbles": true,
              "cancelable": true,
            },
          ),
        ),
    )
    act(
      () => {
        field->writeValue(text)
        field->dispatchEvent(event("input", {"bubbles": true}))
      },
    )
  })
  on.step("the person pastes {string} in the field of atom {string}", (
    text: string,
    id: string,
  ) => {
    let field = fieldOf(id)
    let transfer = {getData: _ => text}
    let paste = event("paste", {"bubbles": true})
    paste->defineClipboard({"value": transfer})
    let before = inputEvent(
      "beforeinput",
      {
        "inputType": "insertFromPaste",
        "data": Nullable.null,
        "bubbles": true,
        "cancelable": true,
      },
    )
    before->defineTransfer({"value": transfer})
    act(() => field->dispatchEvent(paste))
    act(() => field->dispatchEvent(before))
  })
  on.step("the person selects the text in the field of atom {string}", (id: string) => {
    let field = fieldOf(id)
    act(
      () => {
        selection()->selectAllChildren(field)
        dispatchOnDocument(event("selectionchange", {"bubbles": false}))
      },
    )
  })
  on.step("atom {string} draws its editor in place", (id: string) =>
    expect(drawn(id)->querySelector(".exercise--editing")->Nullable.toOption->Option.isSome).toBe(
      true,
    )
  )
  on.step("atom {string} draws the exercise {string}", (id: string, text: string) =>
    expect(
      drawn(id)
      ->querySelector(".exercise:not(.exercise--editing) .exercise__text")
      ->Nullable.toOption
      ->Option.map(textContent),
    ).toEqual(Some(text))
  )
  on.step("no floater is drawn", () => {
    let (_, container) = settled()
    expect(container->querySelector(".widget")->Nullable.toOption->Option.isSome).toBe(false)
  })
  on.step("the floater holds the editor of atom {string}", (id: string) => {
    let (state, container) = settled()
    if state.editor != Some(id) {
      panic(`The editor of atom ${id} is not open`)
    }
    expect(container->querySelector(".widget .placement")->Nullable.toOption->Option.isSome).toBe(
      true,
    )
  })
  on.step("the blocks are", (table: array<array<string>>) => {
    let (state, _) = settled()
    expect(Typed.shown(state.live.typed).blocks).toEqual(blocksOf(table))
  })

  on.step("the live atoms are", (table: array<array<string>>) => {
    let (state, _) = settled()
    let shownOf = (id: string) =>
      switch (state.live.live->Dict.get(id), lives->Dict.get(id)) {
      | (Some(_), Some(text)) => text
      | _ => "nothing"
      }
    let expected = toRecords(table)->Array.map((row: liveRow) => (row.atom, row.live))
    let ids = state.live.live->Dict.keysToArray->Array.toSorted(String.compare)
    expect(ids->Array.map(id => (id, shownOf(id)))).toEqual(
      expected->Array.toSorted(((a, _), (b, _)) => String.compare(a, b)),
    )
  })
  on.step("the live atoms are empty", () => {
    let (state, _) = settled()
    expect(state.live.live->Dict.keysToArray).toEqual([])
  })
  on.step("the loader has run", (table: array<array<string>>) => {
    ignore(settled())
    expect(runs).toEqual(
      toRecords(table)->Array.map(
        (row: runRow): run => {
          atom: row.atom,
          use: row.use,
          previous: row.previous,
        },
      ),
    )
  })
  on.step("the loader was called once for each atom", (table: array<array<string>>) => {
    ignore(settled())
    expect(runs->Array.map(run => run.atom)->Array.toSorted(String.compare)).toEqual(
      toRecords(table)->Array.map((row: idRow) => row.atom)->Array.toSorted(String.compare),
    )
  })

  on.step("the box holds atom {string}", (id: string) =>
    expect(doc().editing->Option.map(editing => editing.atom)).toEqual(Some(id))
  )
  on.step("the box is closed", () => expect(doc().editing).toEqual(None))
  on.step("no editor is open", () => {
    let (state, _) = settled()
    expect(state.editor).toEqual(None)
  })
  on.step("the editor of atom {string} is open", (id: string) => {
    let (state, _) = settled()
    expect(state.editor).toEqual(Some(id))
  })
  on.step("the editor of atom {string} presses {string}", (id: string, labels: string) =>
    expect(
      widgetOf(id)
      ->querySelectorAll(`button[aria-pressed="true"]`)
      ->elements
      ->Array.map(textContent)
      ->Array.join(", "),
    ).toBe(labels)
  )
  on.step("the caret is after atom {string}", (id: string) => {
    let doc = doc()
    let after = doc.blocks->Array.findMap(
      block =>
        block.content.marks
        ->Array.find(mark => mark.kind == Ref(id))
        ->Option.map(mark => {Doc.block: block.id, offset: mark.stop}),
    )
    expect(doc.selection->Option.map(selection => (selection.anchor, selection.focus))).toEqual(
      after->Option.map(point => (point, point)),
    )
  })

  on.step("atom {string} draws missing {string}", (id: string, format: string) =>
    expect(
      drawn(id)->querySelector(".atom__missing")->Nullable.toOption->Option.map(textContent),
    ).toEqual(Some(format))
  )
  on.step("atom {string} draws invalid {string}", (id: string, format: string) =>
    expect(
      drawn(id)->querySelector(".atom__invalid")->Nullable.toOption->Option.map(textContent),
    ).toEqual(Some(format))
  )
  on.step("atom {string} draws a placeholder", (id: string) => {
    let element = drawn(id)
    expect(element->querySelector(".image__placeholder")->Nullable.toOption->Option.isSome).toBe(
      true,
    )
    expect(element->querySelector("img")->Nullable.toOption).toEqual(None)
  })
  on.step("atom {string} draws an image described as {string}", (id: string, description: string) =>
    switch drawn(id)->querySelector("img")->Nullable.toOption {
    | Some(img) => expect(img->alt).toBe(description)
    | None => panic(`Atom ${id} draws no image`)
    }
  )
  on.step("atom {string} draws an image {string} wide, described as {string}", (
    id: string,
    width: string,
    description: string,
  ) =>
    switch drawn(id)->querySelector("img")->Nullable.toOption {
    | Some(img) => expect((img->styleWidth, img->alt)).toEqual((width, description))
    | None => panic(`Atom ${id} draws no image`)
    }
  )

  on.step("atom {string} draws an image floated {string}", (id: string, side: string) =>
    expect(drawn(id)->querySelector(`.image--${side}`)->Nullable.toOption->Option.isSome).toBe(true)
  )

  on.step("the atoms are the same object", () => {
    let (state, _) = settled()
    same("atoms", Obj.magic(state.live.atoms))
  })
  on.step("atom {string} is the same object", (id: string) =>
    same("atom " ++ id, Obj.magic(atomOf(id)))
  )
  on.step("the placement of atom {string} is the same object", (id: string) =>
    same("placement " ++ id, Obj.magic(atomOf(id).placement))
  )
  on.step("the placement of atom {string} is {string}", (id: string, placement: string) =>
    expect(sorted(atomOf(id).placement)).toEqual(sorted(placementOf(placement)))
  )
  on.step("the live atoms are the same object", () => {
    let (state, _) = settled()
    same("live", Obj.magic(state.live.live))
  })
  on.step("the live atom of {string} is the same object", (id: string) => {
    let (state, _) = settled()
    same("live " ++ id, Obj.magic(state.live.live->Dict.get(id)))
  })

  on.step("the typed text is", (table: array<array<string>>) => {
    let (state, _) = settled()
    expect(
      typedAtoms(Typed.typed(state.live.typed), ~shown=Typed.shown(state.live.typed)),
    ).toEqual((atomsOf(table), usesOf(table)))
  })
  on.step("the port receives nothing", () => {
    ignore(settled())
    expect(received.contents).toEqual([])
  })
  on.step("the port receives atom {string} as it came", (id: string) => {
    ignore(settled())
    let ofAtom = (section: Section.t) => (
      section.atoms->Array.find(atom => atom.id == id),
      section.uses->Array.filter(((key, _)) => key->String.startsWith(id ++ ".")),
    )
    let came: Section.t = {
      id: "s",
      blocks: [],
      atoms: givenAtoms.contents,
      uses: givenUses.contents,
    }
    switch received.contents->Array.last {
    | Some(section) => expect(ofAtom(section)).toEqual(ofAtom(came))
    | None => panic("The port received nothing")
    }
  })
})
