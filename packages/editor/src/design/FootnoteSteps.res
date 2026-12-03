open EpureVitest
open World

// Steps for Footnote.feature. The field renders into jsdom with a host that
// keeps what it hears, and the acts go through the DOM. A `\n` in a
// scenario's text is a line break.

@get external innerHTML: Dom.element => string = "innerHTML"

let field = (on: given, written: string, ~editable) => {
  let {editor}: MarkdownSteps.field = MarkdownSteps.field(on, written, ~pause=0, ~editable)
  let find = (selector: string, ~what) =>
    switch editor()->querySelector(selector)->Nullable.toOption {
    | Some(element) => element
    | None => panic(`The field draws no ${what}`)
    }
  let definition = label => find(`[id="fn-${label}"]`, ~what=`definition "${label}"`)
  let numbers = (selector: string) =>
    editor()->querySelectorAll(selector)->elements->Array.map(textContent)->Array.join(", ")

  on.step("the person presses {string}", (key: string) =>
    act(() =>
      editor()->dispatchEvent(
        keyboardEvent("keydown", {"key": key, "bubbles": true, "cancelable": true}),
      )
    )
  )

  on.step("the reference {string} draws {string}", (label: string, html: string) => {
    let link = find(`[id="fnref-${label}"]`, ~what=`reference "${label}"`)
    let reference = link->Browser.closest("sup")->Nullable.getOr(link)
    expect(reference->outerHTML).toBe(serialized(html))
  })
  on.step("the definition {string} draws {string}", (label: string, html: string) =>
    expect(definition(label)->outerHTML).toBe(serialized(html))
  )
  on.step("the references draw the numbers {string}", (shown: string) =>
    expect(numbers("sup.footnote-ref")).toBe(shown)
  )
  on.step("the definitions draw the numbers {string}", (shown: string) =>
    expect(numbers(".footnote .footnote__number")).toBe(shown)
  )
  on.step("the definition {string} draws no number", (label: string) =>
    expect(definition(label)->querySelector(".footnote__number")->Nullable.toOption).toEqual(None)
  )
  on.step("the definition {string} holds {string}", (label: string, html: string) =>
    expect(definition(label)->innerHTML->String.includes(serialized(html))).toBe(true)
  )
  // A folded reference shows its number. A reference that shows its source
  // draws it as text, and no number.
  on.step("the reference {string} shows {string}", (label: string, shown: string) => {
    let source = `[^${label}]`
    let drawn = switch editor()->querySelector(`[id="fnref-${label}"]`)->Nullable.toOption {
    | Some(link) => link->textContent
    | None if editor()->textContent->String.includes(source) => source
    | None => panic(`The field shows no reference "${label}"`)
    }
    expect(drawn).toBe(shown)
  })
}

given1("a markdown field {string}", (on, written: string) => field(on, written, ~editable=true))
given1("a markdown field {string} that the person may only read", (on, written: string) =>
  field(on, written, ~editable=false)
)
