// The editor over one block of inline markdown, for a host that edits
// short texts in place. It is the section's editor in block mode, draws no
// look of its own, and its root is the element the host names. The host's
// blocks give the line its inline atoms and the rules that draw them.

module ViewBlocks = Blocks

open Editor

type halves = View.halves = {before: string, after: string}

// Where the host puts the caret. An offset counts the text as it shows,
// without its markup.
@unboxed type at = | @as("start") Start | @as("end") End | At(int)

type handle = {focus: at => unit}

// The element the root draws as.
@unboxed type tag = | @as("span") Span | @as("p") P | @as("li") Li | @as("h3") H3

let id = "block"

// A DOM id holds only what a selector reads plainly.
let prefixOf = (raw: string) => raw->String.replaceRegExp(/[^A-Za-z0-9_]/g, "") ++ "-"

let ignored: Section.storage = {
  sections: [],
  update: _ => (),
  merge: (~base as _, ~local as _, ~remote) => remote,
}

let core = (blocks: array<ViewBlocks.t>) => blocks->Array.map(ViewBlocks.core)

/** The length of a line in the unit of `focus`. An atom counts as its reference. */
let length = (markdown: string, ~blocks: array<ViewBlocks.t>=[]) =>
  Editor.Page.readLine(markdown, ~blocks=core(blocks)).content.text->String.length

// The block read, with its caret at `offset` when it has one, kept within
// the text.
let read = (markdown: string, ~blocks, ~offset: option<int>): Doc.t => {
  let {content, atoms} = Editor.Page.readLine(markdown, ~blocks)
  let doc: Doc.t = {
    blocks: [{id, form: Paragraph, content}],
    selection: None,
    atoms,
    uses: [],
    editing: None,
    block: true,
  }
  switch offset {
  | Some(offset) =>
    let point: Doc.point = {block: id, offset: Math.Int.min(offset, content.text->String.length)}
    {...doc, selection: Some({anchor: point, focus: point, pending: []})}
  | None => doc
  }
}

let write = (doc: Doc.t, ~blocks) =>
  doc.blocks
  ->Array.map(block => Editor.Page.writeLine(block.content, ~atoms=doc.atoms, ~blocks))
  ->Array.join(" ")

@react.component
let make = (
  ~markdown: string,
  ~onChange: string => unit,
  ~onEnter: halves => unit=_ => (),
  ~onBackspaceAtStart: unit => unit=() => (),
  ~onLeave: unit => unit=() => (),
  ~shortcuts: array<Shortcut.t>=Shortcut.block,
  ~blocks: array<ViewBlocks.t>=[],
  ~tag: tag=Span,
  ~editable=true,
  ~ref: option<React.ref<Nullable.t<handle>>>=?,
) => {
  TiliaReact.useTilia()
  let prefix = prefixOf(React.useId())
  let (state, lineBlocks) = React.useMemo0(() => {
    let lineBlocks = core(blocks)
    let doc = read(markdown, ~blocks=lineBlocks, ~offset=None)
    (
      View.prepare(Storage.write(doc, ~id), ~blocks=[...blocks, {shortcuts: shortcuts}], ~doc),
      lineBlocks,
    )
  })
  let write = doc => write(doc, ~blocks=lineBlocks)
  // The markdown last given or written, and the block as it writes it then.
  let given = React.useRef(markdown)
  let written = React.useRef(write(View.doc(state)))
  let callbacks = React.useRef((onChange, onEnter, onBackspaceAtStart, onLeave))
  callbacks.current = (onChange, onEnter, onBackspaceAtStart, onLeave)

  let onEdit = (doc: Doc.t) => {
    let now = write(doc)
    if now != written.current {
      written.current = now
      given.current = now
      let (onChange, _, _, _) = callbacks.current
      onChange(now)
    }
  }
  let block: View.block = {
    tag: (tag :> string),
    onEnter: halves => {
      let (_, onEnter, _, _) = callbacks.current
      onEnter(halves)
    },
    onBackspaceAtStart: () => {
      let (_, _, onBackspaceAtStart, _) = callbacks.current
      onBackspaceAtStart()
    },
    onLeave: () => {
      let (_, _, _, onLeave) = callbacks.current
      onLeave()
    },
    onEdit,
    write,
  }

  // A new markdown from the host, once no composition is under way. The
  // caret keeps its offset where the text allows.
  let composing = state.composing
  React.useEffect2(() => {
    if markdown != given.current && !composing {
      let offset = View.doc(state).selection->Option.map(({focus}) => focus.offset)
      let loaded = read(markdown, ~blocks=lineBlocks, ~offset)
      View.load(state, loaded)
      given.current = markdown
      written.current = write(loaded)
    }
    None
  }, (markdown, composing))

  React.useImperativeHandle0(ref->Option.flatMap(ref => ref)->Nullable.fromOption, () =>
    Nullable.make({
      focus: at => {
        let length = (View.doc(state).blocks->Array.getUnsafe(0)).content.text->String.length
        let offset = switch at {
        | Start => 0
        | End => length
        | At(offset) => Math.Int.max(0, Math.Int.min(offset, length))
        }
        let point: Doc.point = {block: id, offset}
        View.act(state, ignored, doc => Edit.select(doc, ~anchor=point, ~focus=point))
        state.focusing = true
      },
    })
  )

  <View state storage=ignored block prefix editable />
}
