// The editor over one markdown text, for a host that keeps a text and
// saves it whole. It follows the block editor's convention: the host gives
// `markdown` and receives each edit through `onChange` as the whole text.
// The text is a page: a block nobody edited keeps its bytes.

open Editor

// What the host knows about its text, read once when the field mounts: its
// callout kinds with their labels, its own `:::` blocks, the formats and
// the notations of its atoms, its rules and its shortcuts.
type options = {
  kinds?: array<(string, string)>,
  blocks?: dict<string>,
  formats?: array<string>,
  notations?: array<Page.notation>,
  rules?: dict<Rule.t>,
  shortcuts?: array<Shortcut.t>,
}

type held = {
  read: (string, ~base: Section.t=?) => Page.t,
  mutable page: Page.t,
  state: View.state,
  storage: Section.storage,
}

@react.component
let make = (
  ~markdown: string,
  ~onChange: string => unit,
  ~options: options={},
  ~pause: int=300,
) => {
  TiliaReact.useTilia()
  let kinds = options.kinds->Option.getOr([])
  let opaque = options.blocks->Option.getOr(Dict.make())
  let held = React.useMemo0(() => {
    let names = kinds->Array.map(Pair.first)
    let rules = options.rules->Option.getOr(Dict.make())
    let state = ref(None)
    let taken = id =>
      state.contents->Option.mapOr(false, state => {
        let doc = View.doc(state)
        Doc.block(doc, id)->Option.isSome || doc.atoms->Dict.has(id)
      })
    let read = (text, ~base=?) =>
      Page.read(
        text,
        ~kinds=names,
        ~blocks=opaque,
        ~formats=?options.formats,
        ~notations=?options.notations,
        ~base?,
        ~mint=?base->Option.map(_ => View.fresh(taken)),
      )
    let page = read(markdown)
    let prepared = View.prepare(
      page.section,
      ~rules,
      ~shortcuts=options.shortcuts->Option.getOr(
        names == []
          ? Shortcut.markdown
          : Shortcut.markdown->Array.concat([Shortcut.callout(~kinds=names)]),
      ),
    )
    state := Some(prepared)
    {read, page, state: prepared, storage: Port.silent(~rules)}
  })
  let {state, storage} = held
  // The text last given or received.
  let written = React.useRef(markdown)
  let callback = React.useRef(onChange)
  callback.current = onChange
  let waiting = React.useRef(None)

  let shown = () => Storage.write(View.doc(state), ~id=held.page.section.id)
  // A text whose blocks are all empty paragraphs is written as a text
  // with no block: the paragraph a click makes in an empty field is not
  // an edit.
  let text = () => {
    let section = shown()
    Page.write(
      held.page,
      section.blocks->Array.every(((_, row)) => row == "") ? {...section, blocks: []} : section,
    )
  }
  let tell = () => {
    waiting.current = None
    let text = text()
    if text != written.current {
      written.current = text
      callback.current(text)
    }
  }
  let cancel = () => {
    waiting.current->Option.forEach(clearTimeout)
    waiting.current = None
  }

  React.useEffect0(() => {
    let stops = Tilia.watch(
      () => View.doc(state),
      _ =>
        if pause <= 0 {
          tell()
        } else {
          cancel()
          waiting.current = Some(setTimeout(tell, pause))
        },
    )
    Some(
      () => {
        stops()
        if waiting.current != None {
          cancel()
          tell()
        }
      },
    )
  })

  // A new text from the host replaces the content, once no composition is
  // under way. A block that stays keeps its id, so the caret stays in it.
  let composing = state.composing
  React.useEffect2(() => {
    if markdown != written.current && !composing {
      cancel()
      let page = held.read(markdown, ~base=shown())
      held.page = page
      written.current = markdown
      View.land(
        state,
        {...storage, merge: (~base as _, ~local as _, ~remote) => remote},
        page.section,
      )->ignore
    }
    None
  }, (markdown, composing))

  <View state storage kinds opaque />
}
