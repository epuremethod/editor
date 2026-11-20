// The editor over one markdown text, for a host that keeps a text and
// saves it whole. It follows the block editor's convention: the host gives
// `markdown` and receives each edit through `onChange` as the whole text.
// `Markdown` holds what it does; this draws it, with the frontmatter as
// fields above the text. A host that made the engine gives it as `engine`,
// and `markdown`, `onChange`, `options` and `pause` are then the engine's.

type options = Markdown.options

@react.component
let make = (
  ~markdown: option<string>=?,
  ~onChange: option<string => unit>=?,
  ~options: option<options>=?,
  ~pause: option<int>=?,
  ~engine: option<Markdown.t<'front>>=?,
  ~fields: bool=true,
  ~editable: bool=true,
  ~highlight: option<View.highlight>=?,
) => {
  TiliaReact.useTilia()
  let callback = React.useRef(onChange)
  callback.current = onChange
  let given: option<Markdown.t<dict<JSON.t>>> = engine->Option.map(Obj.magic)
  let own = React.useMemo0(() =>
    switch given {
    | Some(_) => None
    | None =>
      Some(
        Markdown.make(
          ~markdown=markdown->Option.getOr(""),
          ~onChange=text => callback.current->Option.forEach(tell => tell(text)),
          ~options?,
          ~pause?,
        ),
      )
    }
  )
  let engine = switch (given, own) {
  | (Some(engine), _) | (None, Some(engine)) => engine
  | (None, None) => panic("A markdown field has no engine")
  }
  React.useEffect0(() =>
    own->Option.map(own => {
      own.start()
      own.close
    })
  )

  // A new text from the host replaces the content, once no composition is
  // under way.
  let composing = engine.state.composing
  React.useEffect2(() => {
    switch (own, markdown) {
    | (Some(own), Some(markdown)) if !composing => own.land(markdown)
    | _ => ()
    }
    None
  }, (markdown, composing))

  <>
    {fields ? <FrontFields engine editable /> : React.null}
    <View
      state=engine.state
      storage=engine.storage
      kinds=engine.kinds
      opaque=engine.opaque
      editable
      ?highlight
    />
  </>
}
