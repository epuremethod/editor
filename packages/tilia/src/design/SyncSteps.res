open EpureVitest
open Editor
open World

// Steps for Sync.feature. The editor renders into jsdom with a host that
// keeps each update with the version it names. A version is a string. The
// tables hold the port's own text, and time is the test's.

type textRow = {text: string}
type conflictRow = {block: string, before: string, @as("your edit") edit: string}

@module("@epure/vitest")
external given3: (string, (given, 'a, 'b, 'c) => 'r) => unit = "Given"

@new external compositionEvent: (string, {"bubbles": bool}) => Dom.event = "CompositionEvent"

let blocksOf = (table): array<Section.block> =>
  toRecords(table)->Array.map((row: blockRow) => (row.block, row.text))

let editor = (on: given, table, ~version, ~pause=?, ~text=?) => {
  MarkdownSteps.useFakeTimers()
  on.test.onTestFinished(_ => MarkdownSteps.useRealTimers())
  let received: ref<array<(Section.t, string)>> = ref([])
  let done = ref(0)
  let handle: React.ref<Nullable.t<SectionEditor.handle>> = React.createRef()
  let given: ref<(Section.t, string)> = ref((
    {Section.id: "s", blocks: blocksOf(table), atoms: [], uses: []},
    version,
  ))
  let conflicts: ref<array<Conflict.t>> = ref([])
  let element = () => {
    let (section, version) = given.contents
    <SectionEditor
      section
      version
      ?pause
      ?text
      conflicts=conflicts.contents
      onUpdate={(section, over) => received := received.contents->Array.concat([(section, over)])}
      onDone={() => done := done.contents + 1}
      ref={Some(handle)}
    />
  }
  let container = createElement("div")
  appendToBody(container)
  let root = ReactDOM.Client.createRoot(container)
  let draw = () => act(() => root->ReactDOM.Client.Root.render(element()))
  draw()
  let closed = ref(false)
  let close = () =>
    if !closed.contents {
      closed := true
      act(() => root->ReactDOM.Client.Root.unmount())
    }
  on.test.onTestFinished(_ => close())

  let editor = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(editor) => editor
    | None => panic("No section editor is drawn")
    }
  let found = selector =>
    switch container->querySelector(selector)->Nullable.toOption {
    | Some(element) => element
    | None => panic(`Nothing is drawn as ${selector}`)
    }
  let press = (element: Dom.element) =>
    act(() => element->dispatchEvent(mouseEvent("click", {"bubbles": true})))
  let input = (inputType: string) =>
    act(() =>
      editor()->dispatchEvent(
        inputEvent(
          "beforeinput",
          {"inputType": inputType, "data": Nullable.null, "bubbles": true, "cancelable": true},
        ),
      )
    )
  let last = () =>
    switch received.contents->Array.at(-1) {
    | Some(update) => update
    | None => panic("The host received no update")
    }

  on.step("the person types {string} after {string}", (text: string, before: string) =>
    MarkdownSteps.typeAfter(editor(), text, ~before)
  )
  on.step("the person clicks after {string}", (before: string) =>
    MarkdownSteps.clickAfter(editor(), before)
  )
  on.step("the person presses Enter", () => input("insertParagraph"))
  on.step("the person undoes", () => input("historyUndo"))
  on.step("the person starts a composition", () =>
    act(() => editor()->dispatchEvent(compositionEvent("compositionstart", {"bubbles": true})))
  )
  on.step("the person ends the composition", () =>
    act(() => editor()->dispatchEvent(compositionEvent("compositionend", {"bubbles": true})))
  )
  on.step("{number} ms pass", (time: int) => act(() => MarkdownSteps.advanceTimersByTime(time)))
  on.step("the host gives version {string} of the section", (version: string, table) => {
    given := ({Section.id: "s", blocks: blocksOf(table), atoms: [], uses: []}, version)
    draw()
  })
  on.step("the host gives the conflict", table => {
    let (section, _) = given.contents
    let rows: array<conflictRow> = toRecords(table)
    let version = pick => {
      ...section,
      blocks: section.blocks->Array.map(((id, text)) =>
        switch rows->Array.find(row => row.block == id) {
        | Some(row) => (id, pick(row))
        | None => (id, text)
        }
      ),
    }
    conflicts := [{original: version(row => row.before), local: version(row => row.edit)}]
    draw()
  })
  on.step("the host flushes the editor", () =>
    switch handle.current->Nullable.toOption {
    | Some({flush}) => act(() => flush())
    | None => panic("The section editor gives no handle")
    }
  )
  on.step("the host closes the editor", () => close())
  on.step("the person clicks the conflict pill", () => press(found(".conflict-pill")))
  on.step("the person presses merge on block {string}", (id: string) =>
    press(found(`.versions[data-entry="block:${id}"] [data-which="local"] .versions__merge`))
  )
  on.step("the person presses Done", () => press(found(".conflicts__done")))

  on.step("the host receives over version {string}", (version: string, table) => {
    let (section, over) = last()
    expect((section.blocks, over)).toEqual((blocksOf(table), version))
  })
  on.step("the host receives over version {string} the texts", (version: string, table) => {
    let (section, over) = last()
    expect((section.blocks->Array.map(((_, text)) => text->String.trim), over)).toEqual((
      toRecords(table)->Array.map((row: textRow) => row.text),
      version,
    ))
  })
  on.step("the host receives nothing", () => expect(received.contents).toEqual([]))
  on.step("the host received {number} updates", (count: int) =>
    expect(received.contents->Array.length).toBe(count)
  )
  on.step("the editor shows", table =>
    expect(
      editor()
      ->querySelectorAll(`[id^="block-"]`)
      ->elements
      ->Array.map(block => (
        block->getAttribute("id")->Nullable.getOr("")->String.replace("block-", ""),
        Browser.plainText(block),
      )),
    ).toEqual(blocksOf(table))
  )
  on.step("the caret reads {string}", (text: string) =>
    expect(caretIn(editor())).toEqual(Some(text))
  )
  on.step("the editor draws a conflict pill", () =>
    expect(container->querySelector(".conflict-pill")->Nullable.toOption->Option.isSome).toBe(true)
  )
  on.step("the host is told the conflicts are done", () => expect(done.contents).toBe(1))
}

given2("a section editor at version {string}", (on, version: string, table) =>
  editor(on, table, ~version)
)
given3("a section editor at version {string} that pauses {number} ms", (
  on,
  version: string,
  pause: int,
  table,
) => editor(on, table, ~version, ~pause))
given2("a section editor at version {string} whose host merges a text to the landed one", (
  on,
  version: string,
  table,
) => editor(on, table, ~version, ~text=(~original as _, ~local as _, ~remote) => Merged(remote)))
