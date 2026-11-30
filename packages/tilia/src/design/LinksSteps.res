open EpureVitest
open Editor
open World

// Steps for Links.feature. The view renders into jsdom, and the person's
// clicks go through it. The page's tabs are recorded instead of opened.

@val @scope("document")
external queryDocument: string => Nullable.t<Dom.element> = "querySelector"

let section = (on: given, table: array<array<string>>, ~follows) => {
  let given = sectionOf(table)
  let editable = ref(true)
  let finished = cleanup => on.test.onTestFinished(_ => cleanup())
  let opened = tabsOpened(finished)
  let followed: ref<array<string>> = ref([])
  let onFollow = follows ? Some(href => followed := followed.contents->Array.concat([href])) : None
  let storage: Section.storage = {
    sections: [],
    update: _ => (),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }

  let built: ref<option<(View.state, Dom.element)>> = ref(None)
  let ensure = () =>
    switch built.contents {
    | Some(done) => done
    | None =>
      let state = View.prepare(Storage.write(given, ~id="s"))
      View.load(state, given)
      state.focusing = editable.contents
      let container = render(on, <View state storage editable=editable.contents ?onFollow />)
      built := Some((state, container))
      (state, container)
    }
  let root = () => {
    let (_, container) = ensure()
    switch container->querySelector(".editor")->Nullable.toOption {
    | Some(root) => root
    | None => panic("No section editor is drawn")
    }
  }
  let link = (text: string) => {
    let (_, container) = ensure()
    switch container->querySelectorAll("a")->elements->Array.find(a => textContent(a) == text) {
    | Some(a) => a
    | None => panic(`No link reads ${text}`)
    }
  }
  let card = () => {
    ensure()->ignore
    queryDocument(".link-card")->Nullable.toOption
  }
  let shownCard = () =>
    switch card() {
    | Some(card) => card
    | None => panic("No link card shows")
    }
  let press = (text: string, ~command) => {
    let mac = Browser.isMac()
    let link = link(text)
    let mouse = kind =>
      act(() =>
        link->dispatchEvent(
          commandMouseEvent(
            kind,
            {
              "bubbles": true,
              "cancelable": true,
              "metaKey": command && mac,
              "ctrlKey": command && !mac,
            },
          ),
        )
      )
    mouse("mousedown")
    mouse("mouseup")
  }
  let key = (target: Dom.element, key: string) =>
    act(() =>
      target->dispatchEvent(
        keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
      )
    )
  let write = (address: string, ~pressing) => {
    let field = switch shownCard()->querySelector("input")->Nullable.toOption {
    | Some(field) => field
    | None => panic("The card shows no address to write")
    }
    act(() => {
      field->writeValue(address)
      field->dispatchEvent(event("input", {"bubbles": true}))
    })
    key(field, pressing)
  }

  on.step("the person may only read the section", () => editable := false)
  on.step("the person command-clicks the link {string}", (text: string) =>
    press(text, ~command=true)
  )
  on.step("the person clicks the link {string}", (text: string) => press(text, ~command=false))
  on.step("the person presses {string} in the card", (name: string) => {
    let button = switch shownCard()
    ->querySelectorAll("button")
    ->elements
    ->Array.find(button => textContent(button) == name) {
    | Some(button) => button
    | None => panic(`The card shows no button ${name}`)
    }
    act(() =>
      button->dispatchEvent(
        cancelableMouseEvent("mousedown", {"bubbles": true, "cancelable": true}),
      )
    )
    act(() =>
      button->dispatchEvent(
        clickEvent("click", {"bubbles": true, "cancelable": true, "detail": 1, "shiftKey": false}),
      )
    )
  })
  on.step("the person writes {string} in the address and presses Enter", (address: string) =>
    write(address, ~pressing="Enter")
  )
  on.step("the person writes {string} in the address and presses Escape", (address: string) =>
    write(address, ~pressing="Escape")
  )
  on.step("the person presses Escape", () => key(root(), "Escape"))
  on.step("the person moves the caret to the end of block {string}", (id: string) => {
    let (state, _) = ensure()
    let point = Doc.block(View.doc(state), id)->Option.map(block => {
      Doc.block: id,
      offset: block.content.text->String.length,
    })
    switch point {
    | Some(point) => act(() => View.act(state, storage, doc => Edit.placeAt(doc, point)))
    | None => panic(`No block ${id}`)
    }
  })

  on.step("the card shows {string}", (address: string) =>
    expect(
      shownCard()
      ->querySelector(".link-card__address")
      ->Nullable.toOption
      ->Option.map(textContent),
    ).toEqual(Some(address))
  )
  on.step("no card shows", () => expect(card()->Option.isSome).toBe(false))
  on.step("the host follows {string}", (href: string) => expect(followed.contents).toEqual([href]))
  on.step("the browser goes to {string} in the same tab", (href: string) =>
    expect(opened).toEqual([(href, "_self")])
  )
  on.step("the browser opens {string} in a new tab", (href: string) =>
    expect(opened).toEqual([(href, "_blank")])
  )
  on.step("the browser opens nothing", () => expect(opened).toEqual([]))
  on.step("the link {string} has no hint", (text: string) =>
    expect(link(text)->getAttribute("title")->Nullable.toOption).toEqual(None)
  )
  on.step("the caret reads {string}", (text: string) => expect(caretIn(root())).toEqual(Some(text)))
  on.step("block {string} reads {string}", (id: string, text: string) => {
    let (state, _) = ensure()
    expect(
      Doc.block(View.doc(state), id)->Option.map(block => Inline.write(block.content)),
    ).toEqual(Some(text))
  })
}

given1("a section", (on, table: array<array<string>>) => section(on, table, ~follows=false))
given1("a section with a host that follows links", (on, table: array<array<string>>) =>
  section(on, table, ~follows=true)
)
