open EpureVitest
open Editor
open World

// Steps for Callout.feature. The view renders into jsdom with the host's
// removable kinds, and the acts go through the × it draws.

type lineRow = {line: string}
type htmlRow = {html: string}

@send external closest: (Dom.element, string) => Nullable.t<Dom.element> = "closest"
@get external lastElementChild: Dom.element => Nullable.t<Dom.element> = "lastElementChild"
@get external firstElementChild: Dom.element => Dom.element = "firstElementChild"
@get external content: Dom.element => Dom.element = "content"
@set external setInnerHTML: (Dom.element, string) => unit = "innerHTML"
@send external isEqualNode: (Dom.element, Dom.element) => bool = "isEqualNode"

let idsOf = (written: string) => written->String.split(", ")

given2("a section whose host removes {string}", (on, kind: string, table) => {
  let given = Notation.read(
    toRecords(table)->Array.map((row: lineRow) => row.line)->Array.join("\n"),
  ).doc
  let editable = ref(true)
  let received: ref<array<Section.t>> = ref([])
  let storage: Section.storage = {
    sections: [],
    update: sections => received := Array.concat(received.contents, sections),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }
  let pressed: ref<option<Dom.event>> = ref(None)
  let kinds = [("comment", "Comment"), ("note", "Note")]->Array.map(((name, label)) => {
    Editor.Blocks.name,
    label,
    removable: name == kind,
  })

  let built: ref<option<(View.state, Dom.element)>> = ref(None)
  let ensure = () =>
    switch built.contents {
    | Some(done) => done
    | None =>
      let state = View.prepare(Storage.write(given, ~id="s"), ~blocks=[{kinds: kinds}])
      View.load(state, given)
      let container = render(on, <View state storage editable=editable.contents />)
      built := Some((state, container))
      (state, container)
    }
  let headOf = (id: string) => {
    let (_, container) = ensure()
    switch container
    ->querySelector(`#block-${id}`)
    ->Nullable.toOption
    ->Option.flatMap(start => start->closest(".callout")->Nullable.toOption)
    ->Option.flatMap(callout => callout->querySelector(".callout__head")->Nullable.toOption) {
    | Some(head) => head
    | None => panic(`No callout starts at block ${id}`)
    }
  }
  let removeOf = (id: string) =>
    switch headOf(id)->querySelector(".callout__remove")->Nullable.toOption {
    | Some(button) => button
    | None => panic(`Callout ${id} draws no ×`)
    }
  let ids = () => {
    let (state, _) = ensure()
    View.doc(state).blocks->Array.map(block => block.id)
  }

  on.step("the person may only read the section", () => editable := false)
  on.step("the person clicks the × of callout {string}", (id: string) => {
    let button = removeOf(id)
    let down = cancelableMouseEvent("mousedown", {"bubbles": true, "cancelable": true})
    act(() => button->dispatchEvent(down))
    act(() => button->dispatchEvent(mouseEvent("click", {"bubbles": true})))
    pressed := Some(down)
  })
  on.step("the person presses {string} on the × of callout {string}", (
    key: string,
    id: string,
  ) => {
    let button = removeOf(id)
    act(
      () =>
        button->dispatchEvent(
          keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
        ),
    )
  })
  on.step("the person undoes", () => {
    let (_, container) = ensure()
    switch container->querySelector(".editor")->Nullable.toOption {
    | Some(root) =>
      act(
        () =>
          root->dispatchEvent(
            inputEvent(
              "beforeinput",
              {
                "inputType": "historyUndo",
                "data": Nullable.null,
                "bubbles": true,
                "cancelable": true,
              },
            ),
          ),
      )
    | None => panic("No section editor is drawn")
    }
  })

  // The order of attributes is the renderer's, so the two elements are
  // compared as nodes.
  on.step("callout {string} ends its head with", (id: string, table) => {
    let wanted = createElement("template")
    toRecords(table)->Array.forEach((row: htmlRow) => wanted->setInnerHTML(row.html))
    let drawn = headOf(id)->lastElementChild->Nullable.toOption
    expect(
      drawn->Option.mapOr(false, drawn => drawn->isEqualNode(wanted->content->firstElementChild)),
    ).toBe(true)
  })
  on.step("callout {string} draws no ×", (id: string) =>
    expect(headOf(id)->querySelector(".callout__remove")->Nullable.toOption).toEqual(None)
  )
  on.step("the section holds blocks {string}", (written: string) =>
    expect(ids()).toEqual(idsOf(written))
  )
  on.step("the port receives once the blocks {string}", (written: string) =>
    expect(
      received.contents->Array.map(section => section.blocks->Array.map(((id, _)) => id)),
    ).toEqual([idsOf(written)])
  )
  on.step("the mouse down was prevented", () =>
    expect(pressed.contents->Option.map(defaultPrevented)).toEqual(Some(true))
  )
})
