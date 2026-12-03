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
  let paned: ref<option<paned>> = ref(None)
  let rules = rules(~records, ~paned)
  let editable = ref(true)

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
      let state = View.prepare(
        row,
        ~blocks=[{rules, colons: Dict.fromArray([("figure", "image")])}],
      )
      View.load(state, given.contents)
      let container = render(on, <View state storage editable=editable.contents />)
      let live = state.live
      before->Dict.set("atoms", Obj.magic(live.atoms))
      live.atoms
      ->Dict.toArray
      ->Array.forEach(((id, atom)) => {
        before->Dict.set("atom " ++ id, Obj.magic(atom))
        before->Dict.set("placement " ++ id, Obj.magic(atom.placement))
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
  let pointed = (id: string, kind: string, ~detail=1, ~shiftKey=false) => {
    let atom = drawn(id)
    act(() =>
      atom->dispatchEvent(
        clickEvent(
          kind,
          {"bubbles": true, "cancelable": true, "detail": detail, "shiftKey": shiftKey},
        ),
      )
    )
  }
  let click = (id: string) => {
    pointed(id, "mousedown")
    pointed(id, "mouseup")
  }
  let editorRoot = () => {
    let (_, container) = settled()
    switch container->querySelector(".editor")->Nullable.toOption {
    | Some(root) => root
    | None => panic("No section editor is drawn")
    }
  }
  let blockOf = (id: string) =>
    switch Doc.block(doc(), id) {
    | Some(block) => block
    | None => panic(`No block ${id}`)
    }
  let endOf = (id: string) => {Doc.block: id, offset: blockOf(id).content.text->String.length}
  let ends = () => doc().selection->Option.map(selection => (selection.anchor, selection.focus))
  // The edge of block `second` away from block `first`.
  let farEdge = (first: string, second: string) => {
    let index = id => doc().blocks->Array.findIndex(block => block.id == id)
    index(second) > index(first) ? endOf(second) : {Doc.block: second, offset: 0}
  }
  // The callbacks of the atom's pane, selecting the atom first when it is
  // not. A display shows its pane on the second click.
  let paneOf = (id: string) => {
    let shown = () => {
      let (state, _) = settled()
      state.selected == Some(id)
    }
    if !shown() {
      click(id)
    }
    if !shown() {
      click(id)
    }
    switch paned.contents {
    | Some(callbacks) => callbacks
    | None => panic(`The pane of atom ${id} is not shown`)
    }
  }
  let changeOf = (id: string) =>
    switch paneOf(id) {
    | (Some(onChange), _) => onChange
    | (None, _) => panic(`The pane of atom ${id} is read-only`)
    }
  let widgetOf = (id: string) => {
    ignore(paneOf(id))
    let (_, container) = settled()
    switch container->querySelector(".pane .placement")->Nullable.toOption {
    | Some(widget) => widget
    | None => panic(`The pane of atom ${id} draws no widget`)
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
  on.step("the person may only read the section", () => editable := false)

  on.step("the person clicks atom {string}", (id: string) => click(id))
  on.step("the person clicks atom {string} twice", (id: string) => {
    click(id)
    click(id)
  })
  on.step("the person clicks atom {string} three times", (id: string) => {
    click(id)
    click(id)
    click(id)
  })
  // A browser sends both mouse downs of a double click before the
  // `dblclick`.
  on.step("the person double-clicks atom {string}", (id: string) => {
    pointed(id, "mousedown", ~detail=1)
    pointed(id, "mouseup", ~detail=1)
    pointed(id, "mousedown", ~detail=2)
    pointed(id, "mouseup", ~detail=2)
    pointed(id, "dblclick", ~detail=2)
  })
  on.step("the person clicks atom {string} with Shift", (id: string) => {
    pointed(id, "mousedown", ~shiftKey=true)
    pointed(id, "mouseup", ~shiftKey=true)
  })
  // jsdom lays nothing out, so the view finds the point under the pointer
  // from the element the move lands on.
  on.step("the person drags from atom {string} to block {string}", (id: string, block: string) => {
    let (_, container) = settled()
    switch container->querySelector(`#block-${block}`)->Nullable.toOption {
    | Some(element) =>
      pointed(id, "mousedown")
      act(() => element->dispatchEvent(moveEvent("mousemove", {"bubbles": true, "buttons": 1})))
      act(() => element->dispatchEvent(moveEvent("mouseup", {"bubbles": true, "buttons": 0})))
    | None => panic(`No block ${block} is drawn`)
    }
  })
  // A browser splits the block on an Enter whose keydown the editor lets
  // pass.
  on.step("the person presses Enter", () => {
    let root = editorRoot()
    let down = keyboardEvent("keydown", {"key": "Enter", "bubbles": true, "cancelable": true})
    act(() => root->dispatchEvent(down))
    if !defaultPrevented(down) {
      act(
        () =>
          root->dispatchEvent(
            inputEvent(
              "beforeinput",
              {
                "inputType": "insertParagraph",
                "data": Nullable.null,
                "bubbles": true,
                "cancelable": true,
              },
            ),
          ),
      )
    }
  })
  on.step("the person pastes", table => {
    let event = inputEvent(
      "beforeinput",
      {"inputType": "insertFromPaste", "data": Nullable.null, "bubbles": true, "cancelable": true},
    )
    let text = toRecords(table)->Array.map((row: textRow) => row.text)->Array.join("\n")
    defineTransfer(event, {"value": {getData: _ => text}})
    let root = editorRoot()
    act(() => root->dispatchEvent(event))
  })
  on.step("the person presses Escape in the pane of atom {string}", (id: string) => {
    let (state, container) = settled()
    switch (state.selected, container->querySelector(".pane")->Nullable.toOption) {
    | (Some(selected), Some(pane)) if selected == id =>
      act(
        () =>
          pane->dispatchEvent(
            keyboardEvent("keydown", {"key": "Escape", "bubbles": true, "cancelable": true}),
          ),
      )
    | _ => panic(`The pane of atom ${id} is not shown`)
    }
  })
  on.step("the person embeds image {string}", (id: string) =>
    apply(doc => Edit.embed(doc, ~atom=id, ~block="embedded", ~format="image", ~value=String(""), ~uses=[]))
  )
  on.step("the person types {string}", (text: string) => {
    let at = text->String.indexOf(caret)
    let plain = text->String.replace(caret, "")
    apply(doc => Edit.input(doc, ~text=plain, ~anchor=at, ~focus=at))
  })
  on.step("the person edits atom {string} to read {string}", (id: string, text: string) =>
    apply(doc => Edit.edit(doc, ~id, ~text))
  )
  on.step("the person edits atom {string} to read the lines", (id: string, table) =>
    apply(doc =>
      Edit.edit(doc, ~id, ~text=toRecords(table)->Array.map((row: textRow) => row.text)->Array.join("\n"))
    )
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
  on.step("the pane of atom {string} changes its placement to {string}", (
    id: string,
    placement: string,
  ) => {
    let onChange = changeOf(id)
    act(() => onChange({placement: Placement.read(placementOf(placement))}))
  })
  on.step("the pane of atom {string} writes its use {string} as {string}", (
    id: string,
    slot: string,
    row: string,
  ) => {
    let onChange = changeOf(id)
    act(() => onChange({uses: Dict.fromArray([(`${id}.${slot}`, row)])}))
  })
  on.step("the pane of atom {string} leaves", (id: string) => {
    let (_, onLeave) = paneOf(id)
    act(onLeave)
  })
  on.step("the section is saved", () => {
    let (state, _) = settled()
    act(() => View.save(state, storage))
  })
  on.step("the person presses {string} in the pane of atom {string}", (label: string, id: string) =>
    switch widgetOf(id)
    ->querySelectorAll("button")
    ->elements
    ->Array.find(button => button->textContent == label) {
    | Some(button) => act(() => button->dispatchEvent(mouseEvent("click", {"bubbles": true})))
    | None => panic(`The pane of atom ${id} has no button ${label}`)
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
    | None => panic(`The pane of atom ${id} cannot replace its image`)
    }
  )

  // The field of an atom's editor, where the person types.
  let fieldOf = (id: string) =>
    switch drawn(id)->querySelector(".exercise__field")->Nullable.toOption {
    | Some(field) => field
    | None => panic(`Atom ${id} draws no field`)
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
    act(
      () => {
        field->dispatchEvent(down)
        if !defaultPrevented(down) {
          field->Browser.focus
        }
      },
    )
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
  // The block editor an atom's editor holds, where the person types.
  let editorOf = (id: string) =>
    switch drawn(id)->querySelector("[data-editor]")->Nullable.toOption {
    | Some(editor) => editor
    | None => panic(`Atom ${id} draws no block editor`)
    }
  on.step("the person types {string} in the block editor of atom {string}", (text: string, id: string) =>
    typeInto(editorOf(id), text)
  )
  on.step("the person presses {string} in the block editor of atom {string}", (key: string, id: string) => {
    let editor = editorOf(id)
    act(
      () =>
        editor->dispatchEvent(
          keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
        ),
    )
  })
  on.step("the section's caret reads {string}", (text: string) => {
    let shown = doc()
    let read = shown.selection->Option.flatMap(
      ({focus}) =>
        Doc.block(shown, focus.block)->Option.map(
          block => {
            let plain = block.content.text
            plain->String.slice(~start=0, ~end=focus.offset) ++
            caret ++
            plain->String.slice(~start=focus.offset)
          },
        ),
    )
    expect(read).toEqual(Some(text))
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
  on.step("the field of atom {string} holds {string}", (id: string, text: string) =>
    expect(fieldOf(id)->value).toBe(text)
  )
  on.step("the field of atom {string} has the focus", (id: string) =>
    expect(activeElement->Nullable.toOption === Some(fieldOf(id))).toBe(true)
  )
  on.step("the section is not editable", () => {
    let (_, container) = settled()
    expect(
      container
      ->querySelector(".editor")
      ->Nullable.toOption
      ->Option.flatMap(editor => editor->getAttribute("contenteditable")->Nullable.toOption),
    ).toEqual(Some("false"))
  })
  on.step("the floater holds the pane of atom {string}", (id: string) => {
    let (state, container) = settled()
    expect(state.selected).toEqual(Some(id))
    expect(container->querySelector(".pane .placement")->Nullable.toOption->Option.isSome).toBe(
      true,
    )
  })
  on.step("the blocks are", (table: array<array<string>>) => {
    let (state, _) = settled()
    expect(Typed.shown(state.live.typed).blocks).toEqual(blocksOf(table))
  })

  on.step("the box holds atom {string}", (id: string) =>
    expect(doc().editing->Option.map(editing => editing.atom)).toEqual(Some(id))
  )
  on.step("the box is closed", () => expect(doc().editing).toEqual(None))
  on.step("the box holds {string}", (text: string) => {
    let (_, container) = settled()
    switch container->querySelector(".box textarea")->Nullable.toOption {
    | Some(box) => expect(box->value).toBe(text)
    | None => panic("No box is drawn")
    }
  })
  on.step("the box is read-only", () => {
    let (_, container) = settled()
    switch container->querySelector(".box textarea")->Nullable.toOption {
    | Some(box) => expect(box->readOnly).toBe(true)
    | None => panic("No box is drawn")
    }
  })
  on.step("the box is {number} rows by {number} columns", (rows: int, cols: int) => {
    let (_, container) = settled()
    switch container->querySelector(".box textarea")->Nullable.toOption {
    | Some(box) => expect((
        box->getAttribute("rows")->Nullable.toOption,
        box->getAttribute("cols")->Nullable.toOption,
      )).toEqual((
        Some(rows->Int.toString),
        Some(cols->Int.toString),
      ))
    | None => panic("No box is drawn")
    }
  })
  on.step("no pane is shown", () => {
    let (state, container) = settled()
    expect((state.selected, container->querySelector(".pane")->Nullable.toOption)).toEqual((
      None,
      None,
    ))
  })
  on.step("the pane of atom {string} is shown", (id: string) => {
    let (state, container) = settled()
    expect(state.selected).toEqual(Some(id))
    expect(container->querySelector(".pane")->Nullable.toOption->Option.isSome).toBe(true)
  })
  on.step("block {string} is selected whole", (id: string) => {
    expect(ends()).toEqual(Some(({Doc.block: id, offset: 0}, endOf(id))))
    expect(Edit.held(doc())).toEqual([id])
  })
  on.step("block {string} draws as selected", (id: string) => {
    let (_, container) = settled()
    switch container->querySelector(`#block-${id}`)->Nullable.toOption {
    | Some(element) =>
      expect(element->getAttribute("data-selected")->Nullable.toOption->Option.isSome).toBe(true)
    | None => panic(`No block ${id} is drawn`)
    }
  })
  on.step("the selection runs from the end of block {string} through block {string}", (
    first: string,
    second: string,
  ) => expect(ends()).toEqual(Some((endOf(first), farEdge(first, second)))))
  on.step("the selection runs from the start of block {string} through block {string}", (
    first: string,
    second: string,
  ) => expect(ends()).toEqual(Some(({Doc.block: first, offset: 0}, farEdge(first, second)))))
  on.step("the pane of atom {string} is read-only", (id: string) =>
    switch paneOf(id) {
    | (onChange, _) => expect(onChange->Option.isNone).toBe(true)
    }
  )
  on.step("the pane of atom {string} presses {string}", (id: string, labels: string) =>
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
  on.step("atom {string} draws {string}", (id: string, text: string) =>
    expect(drawn(id)->textContent).toBe(text)
  )
  on.step("atom {string} draws a placeholder of {string}", (id: string, ratio: string) =>
    switch drawn(id)->querySelector(".image__placeholder")->Nullable.toOption {
    | Some(placeholder) => expect(placeholder->aspectRatio).toBe(ratio)
    | None => panic(`Atom ${id} draws no placeholder`)
    }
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
