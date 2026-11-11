open EpureVitest
open Editor
open World

// Steps for Links.feature. The view renders into jsdom, and the person's
// clicks go through it. The page's tabs are recorded instead of opened.

given1("a section", (on, table: array<array<string>>) => {
  let given = sectionOf(table)
  let editable = ref(true)
  let finished = cleanup => on.test.onTestFinished(_ => cleanup())
  let opened = tabsOpened(finished)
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
      let state = View.prepare(Storage.write(given, ~id="s"), ~rules=Dict.make())
      View.load(state, given)
      let container = render(on, <View state storage editable=editable.contents />)
      built := Some((state, container))
      (state, container)
    }
  let link = (text: string) => {
    let (_, container) = ensure()
    switch container->querySelectorAll("a")->elements->Array.find(a => textContent(a) == text) {
    | Some(a) => a
    | None => panic(`No link reads ${text}`)
    }
  }
  let press = (text: string, ~command) => {
    let mac = Browser.isMac()
    let link = link(text)
    act(() =>
      link->dispatchEvent(
        commandMouseEvent(
          "mousedown",
          {
            "bubbles": true,
            "cancelable": true,
            "metaKey": command && mac,
            "ctrlKey": command && !mac,
          },
        ),
      )
    )
  }

  on.step("the person may only read the section", () => editable := false)
  on.step("the system is macOS", () => onSystem("MacIntel", finished))
  on.step("the system is Linux", () => onSystem("Linux x86_64", finished))
  on.step("the person command-clicks the link {string}", (text: string) =>
    press(text, ~command=true)
  )
  on.step("the person clicks the link {string}", (text: string) => press(text, ~command=false))
  on.step("the browser opens {string} in a new tab", (href: string) =>
    expect(opened).toEqual([(href, "_blank")])
  )
  on.step("the browser opens nothing", () => expect(opened).toEqual([]))
  on.step("the link {string} has the hint {string}", (text: string, hint: string) =>
    expect(link(text)->getAttribute("title")->Nullable.toOption).toEqual(Some(hint))
  )
  on.step("the link {string} has no hint", (text: string) =>
    expect(link(text)->getAttribute("title")->Nullable.toOption).toEqual(None)
  )
  on.step("the caret is at the end of block {string}", (id: string) => {
    let (state, _) = ensure()
    let doc = View.doc(state)
    let end =
      Doc.block(doc, id)->Option.map(block => {
        Doc.block: id,
        offset: block.content.text->String.length,
      })
    expect(doc.selection->Option.map(selection => (selection.anchor, selection.focus))).toEqual(
      end->Option.map(point => (point, point)),
    )
  })
})
