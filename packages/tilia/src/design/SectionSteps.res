open EpureVitest
open Editor
open World

// Steps for Section.feature. The section renders into jsdom with its
// prefix, and the acts go through the DOM.

given2("a section editor with the prefix {string}", (on, prefix: string, table) => {
  let given = sectionOf(table)
  let storage: Section.storage = {
    sections: [],
    update: _ => (),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }
  let state = View.prepare(Storage.write(given, ~id="s"), ~rules=Dict.make())
  View.load(state, given)
  let container = render(on, <View state storage prefix />)
  let editor = () =>
    switch container->querySelector("[data-editor]")->Nullable.toOption {
    | Some(editor) => editor
    | None => panic("No section editor is drawn")
    }

  on.step("the person types {string}", (text: string) => typeInto(editor(), text))
  on.step("block {string} holds {string}", (id: string, text: string) =>
    expect(Doc.block(View.doc(state), id)->Option.map(block => block.content.text)).toEqual(
      Some(text),
    )
  )
})
