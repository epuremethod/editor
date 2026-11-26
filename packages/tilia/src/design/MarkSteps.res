open EpureVitest
open World

// Steps for Mark.feature. The field renders into jsdom with a host that
// keeps what it hears, and the acts go through the DOM. The host's blocks
// draw the field again from the start. A `\n` in a scenario's text is a
// line break.

let field = (on: given, written: string, ~editable) => {
  let {editor, mount}: MarkdownSteps.field = MarkdownSteps.field(on, written, ~pause=0, ~editable)
  let spans = () => editor()->querySelectorAll("code")->elements
  let only = () =>
    switch spans() {
    | [span] => span
    | found => panic(`The field draws ${Int.toString(found->Array.length)} code spans, not one`)
    }

  on.step("blocks that mark a code span that starts with {string} as {string}", (
    prefix: string,
    name: string,
  ) => mount([{marks: [{prefix, name}]}]))

  on.step("the code span draws {string}", (html: string) =>
    expect(only()->outerHTML).toBe(serialized(html))
  )
  on.step("the code span {string} draws {string}", (text: string, html: string) =>
    switch spans()->Array.find(span => Browser.plainText(span) == text) {
    | Some(span) => expect(span->outerHTML).toBe(serialized(html))
    | None => panic(`The field draws no code span "${text}"`)
    }
  )
  on.step("the code span shows {string}", (shown: string) =>
    expect(only()->textContent).toBe(shown)
  )
}

given1("a markdown field {string}", (on, written: string) => field(on, written, ~editable=true))
given1("a markdown field {string} that the person may only read", (on, written: string) =>
  field(on, written, ~editable=false)
)
