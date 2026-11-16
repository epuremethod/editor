// The frontmatter of a markdown text as fields, one for each key, in the
// order of the file. A field follows the kind of its value: a text, a
// number, a date, a yes or no. A list or a map shows as its encoder writes
// it, and is not changed here. The fields have no look of their own: each
// is a label that carries `data-front`, its key, and `data-kind`, around a bare
// input.

let date = /^\d{4}-\d{2}-\d{2}$/

module Field = {
  @react.component
  let make = TiliaReact.leaf((~engine: Markdown.t<dict<JSON.t>>, ~name: string, ~editable: bool) => {
    let json = engine.json
    // What the person typed in a number field, while it is no number.
    let (draft, setDraft) = React.useState(() => None)
    let set = value => json->Dict.set(name, value)
    let typed = event => (event->ReactEvent.Form.target)["value"]
    let (kind, field) = switch json->Dict.get(name) {
    | Some(Boolean(checked)) => ("box",
      <input
        type_="checkbox"
        checked
        disabled={!editable}
        onChange={event => set(Boolean((event->ReactEvent.Form.target)["checked"]))}
      />)
    | Some(Number(number)) => ("number",
      <input
        type_="number"
        value={draft->Option.getOr(number->Float.toString)}
        readOnly={!editable}
        onBlur={_ => setDraft(_ => None)}
        onChange={event => {
          let text: string = typed(event)
          setDraft(_ => Some(text))
          switch Float.fromString(text) {
          | Some(number) if text->String.trim != "" => set(Number(number))
          | _ => ()
          }
        }}
      />)
    | Some(String(text)) if RegExp.test(date, text) => ("date",
      <input
        type_="date"
        value=text
        readOnly={!editable}
        onChange={event => {
          let chosen: string = typed(event)
          if RegExp.test(date, chosen) {
            set(String(chosen))
          }
        }}
      />)
    | Some((String(_) | Null) as value) => ("text",
      <input
        type_="text"
        value={switch value {
        | String(text) => text
        | _ => ""
        }}
        readOnly={!editable}
        onChange={event => set(String(typed(event)))}
      />)
    | Some(value) => ("source", <pre> {engine.encoder.write(value, ~over="")->React.string} </pre>)
    | None => ("", React.null)
    }
    // The data attributes are set on the node: JSX types no `data-` prop.
    <label
      ref={ReactDOM.Ref.callbackDomRef(node => {
        node
        ->Nullable.toOption
        ->Option.forEach(node => {
          node->Browser.setAttribute("data-front", name)
          node->Browser.setAttribute("data-kind", kind)
        })
        None
      })}>
      <span> {name->React.string} </span>
      field
    </label>
  })
}

@react.component
let make = (~engine: Markdown.t<'front>, ~editable: bool=true) => {
  TiliaReact.useTilia()
  // A field reads the frontmatter alone, whatever the host's value is.
  let engine: Markdown.t<dict<JSON.t>> = Obj.magic(engine)
  switch engine.json->Dict.keysToArray {
  | [] => React.null
  | keys =>
    <div
      ref={ReactDOM.Ref.callbackDomRef(node => {
        node->Nullable.toOption->Option.forEach(node => node->Browser.setAttribute("data-frontmatter", ""))
        None
      })}>
      {keys->Array.map(name => <Field key=name engine name editable />)->React.array}
    </div>
  }
}
