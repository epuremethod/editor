// The dev page: one section of the course in the editor, and under it what
// the port receives, so an act can be watched landing on the host. At
// `/?block` it holds block editors instead, for the operations a block
// editor runs.

open Editor
open Course

// The kinds of callout the dev page knows, each with its label. A click on
// the × of a comment removes it.
let kinds: array<Editor.Blocks.kind> = [
  {name: "note", label: "Note"},
  {name: "proposed", label: "Proposed"},
  {name: "quote", label: "Quote"},
  {name: "comment", label: "Comment", removable: true},
]

let state = View.prepare(section, ~blocks=[{kinds, rules}])
let mint = mint(state)
let mintAtom = mintAtom(state)
let collaborator = Collaborator.make(section)

// An atom as a fixture writes it. An atom without a placement has an empty
// one.
type given = {format: string, value: JSON.t, placement?: dict<JSON.t>}

// The hook a browser test drives: load a document in the notation with its
// atoms, read it back in the notation, and read its atoms.
type hook = {
  load: (string, Nullable.t<dict<given>>, Nullable.t<Doc.editing>) => unit,
  notation: bool => string,
  atoms: unit => dict<Doc.atom>,
  editing: unit => Nullable.t<Doc.editing>,
}
@set external expose: (Dom.window, hook) => unit = "editor"
@val external window: Dom.window = "window"

window->expose({
  load: (source, atoms, editing) =>
    View.load(
      state,
      {
        ...Notation.read(source).doc,
        atoms: atoms
        ->Nullable.toOption
        ->Option.getOr(Dict.make())
        ->Dict.mapValues((atom): Doc.atom => {
          format: atom.format,
          value: atom.value,
          placement: atom.placement->Option.getOr(Dict.make()),
        }),
        editing: editing->Nullable.toOption,
      },
    ),
  notation: labels => Notation.write(View.doc(state), ~labels),
  atoms: () => View.doc(state).atoms,
  editing: () => View.doc(state).editing->Nullable.fromOption,
})

module App = {
  @react.component
  let make = () =>
    <main>
      <h1> {React.string("open sets")} </h1>
      <View state storage mint mintAtom />
      <Collaborator.Toggle sim=collaborator state storage />
      <p className="label"> {React.string("what the port received")} </p>
      <pre className="port" id="port">
        <Received />
      </pre>
    </main>
}

// A plan, as maia's is: each text is a block editor, and Enter leaves the
// first half in its editor and puts the second in a new one under it,
// focused at its start. It holds the same hook. A block editor keeps its
// document to itself, so the hook reads the markdown each one last wrote,
// and the caret from the DOM of the tree they sit in.
module BlockPage = {
  type entry = {key: int, markdown: string}

  @react.component
  let make = (~scope: Browser.node) => {
    let (entries, setEntries) = React.useState(() => [{key: 0, markdown: ""}])
    let latest = React.useRef(entries)
    let next = React.useRef(1)
    let focusing = React.useRef(None)
    let handles: React.ref<dict<React.ref<Nullable.t<Block.handle>>>> = React.useRef(Dict.make())
    let handleOf = (key: int) => {
      let name = Int.toString(key)
      switch handles.current->Dict.get(name) {
      | Some(handle) => handle
      | None =>
        let handle = React.createRef()
        handles.current->Dict.set(name, handle)
        handle
      }
    }
    let change = (update: array<entry> => array<entry>) => {
      latest.current = update(latest.current)
      setEntries(_ => latest.current)
    }
    let mint = () => {
      next.current = next.current + 1
      next.current
    }

    React.useEffect1(() => {
      switch focusing.current {
      | Some((key, offset)) =>
        focusing.current = None
        handleOf(key).current->Nullable.toOption->Option.forEach(({focus}) => focus(At(offset)))
      | None => ()
      }
      None
    }, [entries])

    React.useEffect0(() => {
      window->expose({
        load: (source, _, _) => {
          let {doc} = Notation.read(source, ~block=true)
          let entries =
            doc.blocks->Array.map(block => {key: mint(), markdown: View.markdownOf(doc, block)})
          focusing.current =
            doc.selection->Option.flatMap(({focus}) =>
              entries
              ->Array.get(Doc.find(doc, focus.block)->Option.getOr(0))
              ->Option.map(entry => (entry.key, focus.offset))
            )
          change(_ => entries)
        },
        notation: labels => {
          let roots: array<Browser.node> = scope->Browser.queryAll("[data-editor]")->Browser.listed
          let blocks =
            latest.current->Array.mapWithIndex((entry, index) =>
              Storage.readBlock(entry.markdown, ~id=Notation.letter(index)).blocks->Array.getUnsafe(
                0,
              )
            )
          let selection =
            roots
            ->Array.mapWithIndex((root, index) => {
              let point = (node, offset) =>
                node
                ->Nullable.toOption
                ->Option.filter(node => root->Browser.contains(node))
                ->Option.map(
                  (node): Doc.point => {
                    block: Notation.letter(index),
                    offset: Browser.offsetOf(root, node, offset),
                  },
                )
              Browser.selectionIn(root)
              ->Nullable.toOption
              ->Option.flatMap(
                chosen =>
                  switch (
                    point(chosen->Browser.anchorNode, chosen->Browser.anchorOffset),
                    point(chosen->Browser.focusNode, chosen->Browser.focusOffset),
                  ) {
                  | (Some(anchor), Some(focus)) => Some({Doc.anchor, focus, pending: []})
                  | _ => None
                  },
              )
            })
            ->Array.findMap(found => found)
          Notation.write(
            {blocks, selection, atoms: Dict.make(), uses: [], editing: None, block: true},
            ~labels,
          )
        },
        atoms: () => Dict.make(),
        editing: () => Nullable.null,
      })
      None
    })

    <main>
      {entries
      ->Array.map(({key, markdown}) =>
        <div key={Int.toString(key)}>
          <Block
            markdown
            onChange={written =>
              change(entries =>
                entries->Array.map(
                  entry => entry.key == key ? {...entry, markdown: written} : entry,
                )
              )}
            onEnter={({before, after}) => {
              let added = mint()
              focusing.current = Some((added, 0))
              change(entries =>
                entries->Array.flatMap(
                  entry =>
                    entry.key == key
                      ? [{...entry, markdown: before}, {key: added, markdown: after}]
                      : [entry],
                )
              )
            }}
            ref={Some(handleOf(key))}
          />
        </div>
      )
      ->React.array}
    </main>
  }
}

@val @scope(("window", "location")) external search: string = "search"

let style = `
  :root { color-scheme: light; --black: #000; --grey: #6b6b6b; --faint: #f1f1f1; --bad: #e2231a; }
  body { margin: 0; font-family: Jost, Helvetica, Arial, sans-serif; font-size: 1.15rem; line-height: 1.5; color: var(--black); background: #fff; }
  main { max-width: 46rem; padding: 3rem 2rem; }
  h1 { font-size: 3rem; font-weight: 700; letter-spacing: -0.04em; margin: 0 0 2rem; }
  h1::after { content: ""; display: block; width: 5rem; height: 0.5rem; margin-top: 1rem; background: var(--bad); }
  .editor { outline: none; caret-color: var(--bad); border-top: 2px solid var(--black); padding-top: 1rem; }
  .editor p { margin: 0 0 1rem; min-height: 1.5em; }
  .editor__grip { right: 100%; width: 1.5rem; line-height: 1.5; text-align: center; color: var(--grey); cursor: grab; user-select: none; -webkit-user-select: none; }
  .editor__grip:hover { color: var(--black); }
  .editor__gutter { right: 100%; width: 1.5rem; }
  .editor__line { left: 0; right: 0; z-index: 3; height: 3px; margin-top: -1px; background: var(--bad); pointer-events: none; }
  .editor.editor__ghost { z-index: 1000; margin: 0; padding: 0.5rem 1rem; border: 1px solid var(--grey); background: white; opacity: 0.92; transform: rotate(-1.2deg) scale(1.02); transform-origin: left top; box-shadow: 0 18px 40px rgba(0, 0, 0, 0.28), 0 4px 10px rgba(0, 0, 0, 0.18); max-height: 40vh; overflow: hidden; }
  .editor__ghost > * { margin-top: 0; }
  .editor__ghost > :last-child { margin-bottom: 0; }
  .editor [data-carried] { opacity: 0.3; }
  .editor.editor__ghost--row { box-sizing: content-box; padding: 0.4rem; margin: -0.4rem 0 0 -0.4rem; border: none; overflow: visible; }
  .editor.editor__ghost .table { margin: 0; }
  .editor__column-grip { transform: translateY(-100%); line-height: 1; text-align: center; color: var(--grey); cursor: pointer; user-select: none; -webkit-user-select: none; }
  .editor__column-grip:hover { color: var(--black); }
  .editor__menu { z-index: 1000; left: 0; display: flex; flex-direction: column; min-width: 12rem; padding: 0.25rem 0; border: 1px solid var(--grey); background: white; box-shadow: 0 18px 40px rgba(0, 0, 0, 0.28), 0 4px 10px rgba(0, 0, 0, 0.18); }
  .editor__menu button { display: block; width: 100%; padding: 0.3rem 0.8rem; border: 0; background: none; font: inherit; font-size: 0.9rem; text-align: left; color: var(--black); cursor: pointer; }
  .editor__menu button:hover { background: #f2f2f2; }
  .callout { margin: 0 0 1rem; padding: 0.4rem 0.8rem 0.1rem; border-left: 2px solid var(--black); border-top: 2px solid var(--black); border-bottom: 2px solid var(--black); }
  .callout__head { display: flex; gap: 0.8rem; align-items: baseline; user-select: none; }
  .callout__label { font-size: 0.72rem; font-weight: 700; letter-spacing: 0.3em; text-transform: uppercase; color: var(--bad); cursor: pointer; }
  .table { border-collapse: collapse; margin: 0.8rem 0; }
  .table th, .table td { border: 1px solid #ccc; padding: 0.25rem 0.6rem; min-width: 3rem; }
  .table th { font-weight: 600; text-align: left; }
  .callout__kinds { display: flex; gap: 0.6rem; font-size: 0.72rem; }
  .callout__kind { cursor: pointer; color: var(--grey); }
  .callout__kind--on { color: var(--black); text-decoration: underline; }
  .editor .callout__byline { font-family: "IBM Plex Mono", monospace; font-size: 0.8em; margin: 0 0 0.6rem; }
  .callout__author--empty::after { content: "author"; color: var(--grey-light, #d9d9d9); }
  .callout__date--empty::after { content: "date"; color: var(--grey-light, #d9d9d9); }
  .callout__separator { color: var(--grey, #6b6b6b); }
  .callout__remove { margin-left: auto; padding: 0 0.2rem; border: 0; background: none; font: inherit; font-size: 1rem; line-height: 1; color: var(--grey); cursor: pointer; }
  .callout__remove:hover, .callout__remove:focus-visible { color: var(--bad); }
  @media (min-width: 72rem) { .callout--comment { float: right; clear: right; width: 14rem; margin-right: -17rem; font-size: 0.85rem; } }
  .editor .code { margin: 0 0 1rem; padding: 0.4rem 0.8rem; font-family: "IBM Plex Mono", monospace; font-size: 0.85em; line-height: 1.5; white-space: pre-wrap; background: var(--faint); border-left: 2px solid var(--grey-light, #d9d9d9); position: relative; }
  .code__language { color: var(--grey); font-size: 0.85em; }
  .code[data-highlighted] { color: transparent; caret-color: var(--bad); }
  .code[data-highlighted] .code__language { color: var(--grey); }
  .code__layer { position: absolute; inset: 0; padding: inherit; font: inherit; white-space: inherit; overflow-wrap: inherit; tab-size: inherit; color: var(--black); pointer-events: none; }
  .code__language--empty::after { content: "language"; color: var(--grey-light, #d9d9d9); }
  .code__separator { user-select: none; }
  .editor code { font-family: "IBM Plex Mono", monospace; font-size: 0.85em; background: var(--faint); padding: 0.05em 0.3em; }
  .editor a { color: var(--black); text-decoration: underline; text-decoration-color: var(--bad); text-decoration-thickness: 2px; }
  .atom { display: inline-block; cursor: pointer; border-radius: 2px; }
  .atom:hover { background: var(--faint); }
  .atom:empty, .atom .math:empty { min-width: 1em; min-height: 1em; }
  .atom--display { display: block; text-align: center; padding: 0.5rem 0; }
  .editor .rule { height: 1.5rem; margin: 0 0 1rem; overflow: hidden; caret-color: transparent; cursor: pointer; background: linear-gradient(currentColor, currentColor) center / 100% 1px no-repeat; }
  .editor .footnote-ref a { text-decoration: none; }
  .editor .footnote { font-size: 0.9em; }
  .editor .footnote__number { font-weight: 600; }
  .editor .footnote__back { text-decoration: none; }
  .editor .veil { color: var(--grey-light, #999); }
  .editor code .veil { color: inherit; opacity: 0.5; }
  .editor [data-selected] { outline: 2px solid var(--bad); outline-offset: 2px; }
  .editor [data-selected]::selection, .editor [data-selected] ::selection { background: transparent; }
  .editor td[data-selected], .editor th[data-selected] { outline: none; background: #fbdcd9; box-shadow: inset 0 0 0 1px var(--bad); }
  .editor .table--cells ::selection { background: transparent; }
  .atom__missing, .atom__invalid { font-family: "IBM Plex Mono", monospace; font-size: 0.85em; color: var(--bad); }
  .source { font-family: "IBM Plex Mono", monospace; font-size: 0.85em; }
  .box { z-index: 10; background: #fff; border: 2px solid var(--black); box-shadow: 0 4px 16px rgba(0,0,0,0.12); padding: 0.4rem; }
  .box__source { display: block; width: 24rem; min-height: 1.6em; font-family: "IBM Plex Mono", monospace; font-size: 0.85rem; border: none; outline: none; resize: vertical; }
  .widget { z-index: 10; background: #fff; border: 2px solid var(--bad); box-shadow: 0 4px 16px rgba(0,0,0,0.12); padding: 0.4rem; }
  .widget__source { display: block; width: 24rem; font-family: "IBM Plex Mono", monospace; font-size: 0.85rem; border: none; outline: none; }
  .conflict-pill { margin: 0 0 0.75rem; padding: 0.15rem 0.7rem; border: 1px solid var(--bad); border-radius: 1rem; background: #fff; color: var(--bad); font: inherit; font-size: 0.8rem; cursor: pointer; }
  .conflicts { display: flex; gap: 0.5rem; align-items: center; margin: 0 0 0.75rem; font-size: 0.8rem; }
  .conflicts button { font: inherit; padding: 0.1rem 0.6rem; border: 1px solid var(--black); background: #fff; cursor: pointer; }
  .conflicts button:disabled { opacity: 0.4; cursor: default; }
  .conflicts__done { margin-left: auto; border-color: var(--bad) !important; color: var(--bad); }
  .versions { list-style: none; margin: 0 0 0.25rem; font-size: 0.8em; color: var(--grey); user-select: text; }
  .versions__pair { display: grid; grid-template-columns: 1fr 1fr; gap: 0.5rem; }
  .versions__version { border-left: 2px solid var(--faint); padding-left: 0.5rem; min-width: 0; }
  .versions__version[data-which="local"] { border-left-color: var(--bad); }
  .versions__label, .versions__equals, .versions__current { font-size: 0.75em; letter-spacing: 0.1em; text-transform: uppercase; }
  .versions__equals { margin-left: 0.5rem; }
  .versions__content p, .versions__content h1, .versions__content h2, .versions__content h3, .versions__content li { margin: 0; font-size: 1em; }
  .versions__removed, .removed { font-style: italic; color: var(--grey); }
  .versions__merge { margin-top: 0.2rem; font: inherit; font-size: 0.8em; padding: 0 0.5rem; border: 1px solid var(--bad); background: #fff; color: var(--bad); cursor: pointer; }
  .versions__current { margin: 0.2rem 0 0; }
  .removed { list-style: none; margin: 0 0 1rem; }
  .video { font-family: "IBM Plex Mono", monospace; font-size: 0.85em; background: var(--faint); padding: 0.05em 0.3em; }
  .collaborator { margin: 2rem 0 0; font-size: 0.85rem; color: var(--grey); }
  .collaborator__last { display: block; margin-top: 0.3rem; font-family: "IBM Plex Mono", monospace; font-size: 0.75rem; }
  .label { margin: 3rem 0 0.5rem; font-size: 0.72rem; font-weight: 500; letter-spacing: 0.3em; text-transform: uppercase; color: var(--grey); }
  .port { margin: 0; padding: 1rem 1.2rem; background: var(--faint); font-family: "IBM Plex Mono", monospace; font-size: 0.8rem; white-space: pre-wrap; min-height: 3rem; }
`

@val @scope("document") external head: Dom.element = "head"
@val @scope("document") external createElement: string => Dom.element = "createElement"
@set external textContent: (Dom.element, string) => unit = "textContent"
@send external append: (Dom.element, Dom.element) => unit = "append"

let sheet = createElement("style")
sheet->textContent(style)
head->append(sheet)

@send external attachShadow: (Dom.element, {"mode": string}) => Dom.element = "attachShadow"
@send external appendChild: (Dom.element, Dom.element) => unit = "appendChild"
@set external id: (Dom.element, string) => unit = "id"

// At `/?block&shadow` the plan renders inside a shadow root, as a host that
// keeps its styles apart draws it.
ReactDOM.querySelector("#root")->Option.forEach(root =>
  switch search {
  | "?block" =>
    ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(
      <BlockPage scope=Browser.document />,
    )
  | "?block&shadow" =>
    let host = createElement("div")
    host->id("block-host")
    root->appendChild(host)
    let shadow = host->attachShadow({"mode": "open"})
    let container = createElement("div")
    shadow->appendChild(container)
    ReactDOM.Client.createRoot(container)->ReactDOM.Client.Root.render(<BlockPage scope=shadow />)
  | _ => ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(<App />)
  }
)
