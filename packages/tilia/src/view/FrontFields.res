// The frontmatter of a markdown text as fields, one for each key, in the
// order of the file. A field follows the kind of its value. A text is a
// line of markdown, drawn as a block editor with the engine's blocks, so it
// can hold inline math. A list of texts is a list of those lines, one for
// each item. A number, a date and a yes or no are bare inputs. Any other
// list, and a map, show as their encoder writes them, and are not changed
// here. The fields have no look of their own: each is a label that carries
// `data-front`, its key, and `data-kind`, its kind.

let date = /^\d{4}-\d{2}-\d{2}$/

// The texts of a list that holds at least one item, and only texts.
let textsOf = (value: JSON.t) =>
  switch value {
  | Array(items) if items->Array.length > 0 =>
    items->Array.reduce(Some([]), (texts, item) =>
      switch (texts, item) {
      | (Some(texts), String(text)) => Some(texts->Array.concat([text]))
      | _ => None
      }
    )
  | _ => None
  }

// A list of texts: Enter cuts an item in two, and Backspace at the start of
// an item removes it when it is empty, or joins it to the item before. The
// caret goes where the change leaves it once the items draw again.
module Items = {
  @react.component
  let make = (
    ~items: array<string>,
    ~current: unit => array<string>,
    ~onChange: array<string> => unit,
    ~blocks: array<Blocks.t>,
    ~editable: bool,
  ) => {
    let (pending, setPending) = React.useState((): option<(int, Block.at)> => None)
    let handles: React.ref<array<React.ref<Nullable.t<Block.handle>>>> = React.useRef([])
    let handleAt = index => {
      while handles.current->Array.length <= index {
        handles.current->Array.push(React.createRef())
      }
      handles.current->Array.getUnsafe(index)
    }
    React.useEffect1(() => {
      pending->Option.forEach(((index, at)) => {
        handleAt(index).current->Nullable.toOption->Option.forEach(({focus}) => focus(at))
        setPending(_ => None)
      })
      None
    }, [pending])
    let change = (index, put: array<string>, ~removed=1) => {
      let items = current()
      onChange(items->Array.toSpliced(~start=index, ~remove=removed, ~insert=put))
    }
    <ul>
      {items
      ->Array.mapWithIndex((markdown, index) =>
        <Block
          key={Int.toString(index)}
          markdown
          tag=Li
          blocks
          editable
          ref={Some(handleAt(index))}
          onChange={text => change(index, [text])}
          onEnter={({before, after}) => {
            change(index, [before, after])
            setPending(_ => Some((index + 1, Block.Start)))
          }}
          onBackspaceAtStart={() => {
            let items = current()
            switch (items->Array.get(index - 1), items->Array.get(index)) {
            | (Some(_), Some("")) if index > 0 =>
              change(index, [])
              setPending(_ => Some((index - 1, Block.End)))
            | (Some(previous), Some(text)) if index > 0 =>
              change(index - 1, [previous ++ text], ~removed=2)
              setPending(_ => Some((index - 1, Block.At(Block.length(previous, ~blocks)))))
            | _ => ()
            }
          }}
        />
      )
      ->React.array}
    </ul>
  }
}

module Field = {
  @react.component
  let make = TiliaReact.leaf((~engine: Markdown.t<dict<JSON.t>>, ~name: string, ~editable: bool) => {
    let json = engine.json
    let blocks = [engine.state.blocks]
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
      <Block
        markdown={switch value {
        | String(text) => text
        | _ => ""
        }}
        blocks
        editable
        onChange={text => set(String(text))}
      />)
    | Some(value) if textsOf(value)->Option.isSome =>
      let current = () => json->Dict.get(name)->Option.flatMap(textsOf)->Option.getOr([])
      ("list",
      <Items
        items={current()}
        current
        blocks
        editable
        onChange={texts => set(Array(texts->Array.map(text => JSON.String(text))))}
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
