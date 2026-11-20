// The editor over one section that a host keeps on a server. The host
// gives the section as it stands, with a version, and receives each update
// as the whole section with the version the text was typed over. The host
// passes no merge. `Sync` holds what it does; this draws it.

open Editor

type handle = {flush: unit => unit}

@react.component
let make = (
  ~section: Section.t,
  ~version: 'version,
  ~onUpdate: (Section.t, 'version) => unit,
  ~pause: option<int>=?,
  ~rules: option<dict<Rule.t>>=?,
  ~text: option<Sync.text>=?,
  ~conflicts: array<Conflict.t>=[],
  ~onDone: unit => unit=() => (),
  ~shortcuts: option<array<Shortcut.t>>=?,
  ~mint: option<unit => string>=?,
  ~mintAtom: option<unit => string>=?,
  ~paste: option<View.paste>=?,
  ~editable: bool=true,
  ~paneAt: option<Dom.element>=?,
  ~prefix: option<string>=?,
  ~kinds: option<array<(string, string)>>=?,
  ~removable: option<array<string>>=?,
  ~opaque: option<dict<string>>=?,
  ~ref: option<React.ref<Nullable.t<handle>>>=?,
  ~highlight: option<View.highlight>=?,
) => {
  TiliaReact.useTilia()
  let callback = React.useRef(onUpdate)
  callback.current = onUpdate
  let sync = React.useMemo0(() =>
    Sync.make(
      ~section,
      ~version,
      ~onUpdate=(section, over) => callback.current(section, over),
      ~pause?,
      ~rules?,
      ~text?,
      ~shortcuts?,
    )
  )
  React.useEffect0(() => Some(sync.close))

  // A new section lands once no composition is under way.
  let composing = sync.state.composing
  React.useEffectOnEveryRender(() => {
    if !composing {
      sync.land(section, version)->ignore
    }
    sync.conflicts(conflicts)
    None
  })

  React.useImperativeHandle0(ref->Option.flatMap(ref => ref)->Nullable.fromOption, () =>
    Nullable.make({flush: sync.flush})
  )

  <View
    state=sync.state
    storage=sync.storage
    merge=sync.merge
    onDone
    editable
    ?mint
    ?mintAtom
    ?paste
    ?paneAt
    ?prefix
    ?kinds
    ?removable
    ?opaque
    ?highlight
  />
}
