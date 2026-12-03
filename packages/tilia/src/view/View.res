// The editor over one section: React over contentEditable, with the model
// as the only source of truth. The browser edits text inside a block and
// the model reads it back; every structural act is intercepted and applied
// to the model, and the block whose content changed is rebuilt from it.

// Named before `open Editor`, whose `Blocks` shadows this package's.
module ViewBlocks = Blocks

open Editor

// A conflict the host gave, with a read-only live section for each of its
// two versions, so their atoms load and draw through their rules.
type shown = {conflict: Conflict.t, original: Live.t, local: Live.t}

// An atom of a version, opened read-only.
type opened = {which: Conflict.which, id: Doc.id}

type state = {
  live: Live.t,
  // Bumped for a block whose content changed, so React rebuilds its DOM
  // instead of patching what the browser already touched.
  mutable revisions: dict<int>,
  mutable composing: bool,
  // The selected atom, whose rule's pane shows. The box is the model's
  // state; the pane is the view's.
  mutable selected: option<Doc.id>,
  mutable conflicts: array<shown>,
  // Whether the person clicked the conflict pill, and which conflict the
  // versions show.
  mutable showing: bool,
  mutable at: int,
  mutable version: option<opened>,
  // A focus asked for: the root takes it once the DOM shows the document,
  // so the caret lands on the text the model holds.
  mutable focusing: bool,
  // The link whose card Escape closed, by its block and the start of its
  // mark. A caret that leaves that link clears it.
  mutable dismissed: option<(Doc.id, int)>,
  // The host's blocks, merged.
  blocks: ViewBlocks.t,
  // What typed markdown, or a host's own markers, turn into: tried in
  // order after an input, the first that answers wins.
  shortcuts: array<Shortcut.t>,
}

// The state of an editor over a section, a tilia tree the view observes,
// with the host's blocks merged. A block editor takes no form, so its
// shortcuts are only the blocks' own.
let prepare = (
  section: Section.t,
  ~blocks: array<ViewBlocks.t>=[],
  ~doc: option<Doc.t>=?,
): state => {
  let blocks = ViewBlocks.merge(blocks)
  let doc = doc->Option.getOr(Storage.read(section))
  Tilia.tilia({
    live: Live.make(~row=section, ~doc, ~rules=ViewBlocks.rules(blocks)),
    revisions: Dict.make(),
    composing: false,
    selected: None,
    conflicts: [],
    showing: false,
    at: 0,
    version: None,
    focusing: false,
    dismissed: None,
    blocks,
    shortcuts: Doc.isBlock(doc)
      ? blocks.shortcuts->Option.getOr([])
      : Editor.Blocks.shortcuts(ViewBlocks.core(blocks)),
  })
}

let doc = (state: state) => state.live.typed.doc

let bump = (state: state, id: Doc.id) =>
  state.revisions->Dict.set(id, state.revisions->Dict.get(id)->Option.getOr(0) + 1)

let linkKey = (link: Edit.linked) => (link.block, link.start)

// The link whose card shows: the link that holds the caret, unless Escape
// closed its card.
let carded = (state: state) =>
  Edit.linkAt(doc(state))->Option.filter(link => state.dismissed != Some(linkKey(link)))

let undismiss = (state: state) =>
  switch state.dismissed {
  | Some(dismissed) if Edit.linkAt(doc(state))->Option.map(linkKey) != Some(dismissed) =>
    state.dismissed = None
  | _ => ()
  }

// Replaces the document outright, every block rebuilt, and makes it the
// row. For a host that swaps the section, and for a test that loads a
// scenario.
let load = (state: state, loaded: Doc.t) => {
  loaded.blocks->Array.forEach(block => bump(state, block.id))
  state.selected = None
  state.dismissed = None
  state.live.typed = Typed.make(
    ~row=Storage.write(loaded, ~id=state.live.typed.row.id),
    ~doc=loaded,
  )
  Live.sync(state.live)
}

// The blocks whose content or form an act changed: they are rebuilt. An
// atom that changed draws again through tilia, and its block stays. A
// shortcut the act fired answers a document the browser did not draw: the
// browser drew what was typed, so a block that differs from either is
// rebuilt, even when the shortcut gave back the block as it was.
let rebuild = (state: state, ~before: Doc.t, ~after: Doc.t) => {
  let drawn = switch after.shortcut {
  | Some({typed}) if before.shortcut !== after.shortcut => [before, typed]
  | _ => [before]
  }
  after.blocks->Array.forEach(block =>
    if (
      drawn->Array.some(doc =>
        switch Doc.block(doc, block.id) {
        | Some(old) => old.content != block.content || old.form != block.form
        | None => true
        }
      )
    ) {
      bump(state, block.id)
    }
  )
}

// Applies an act through the core: an act that keeps the block list is
// typed, and any other is saved.
// An atom the person adds, by a shortcut or from the host's menu, shows its
// pane when its rule has one, unless `shows` is false, as for a paste. A
// selected atom that an act removes closes.
let act = (state: state, storage: Section.storage, edit: Doc.t => Doc.t, ~shows=true) => {
  let before = doc(state)
  let typed = Typed.act(state.live.typed, storage, edit)
  rebuild(state, ~before, ~after=typed.doc)
  state.live.typed = typed
  Live.sync(state.live)
  undismiss(state)
  let added =
    typed.doc.atoms
    ->Dict.toArray
    ->Array.filter(((id, atom)) =>
      shows &&
      !(before.atoms->Dict.has(id)) &&
      state.live.rules
      ->Dict.get(atom.format)
      ->Option.mapOr(false, rule => rule.paned && rule.parses(atom.value))
    )
  switch added->Array.get(0) {
  | Some((id, _)) => state.selected = Some(id)
  | None =>
    if state.selected->Option.mapOr(false, id => !(typed.doc.atoms->Dict.has(id))) {
      state.selected = None
    }
  }
}

// Undo or redo through the core: the blocks it changed are rebuilt.
let travel = (
  state: state,
  storage: Section.storage,
  move: (Typed.t, Section.storage) => Typed.t,
) => {
  let before = doc(state)
  let typed = move(state.live.typed, storage)
  rebuild(state, ~before, ~after=typed.doc)
  state.live.typed = typed
  Live.sync(state.live)
  undismiss(state)
}

// Writes the typed text to the port. The host decides when.
let save = (state: state, storage: Section.storage) => {
  state.live.typed = Typed.save(state.live.typed, storage)
}

// A row that landed, through the port's merge. Answers the blocks it
// rebuilt.
let land = (state: state, storage: Section.storage, remote: Section.t) => {
  let before = doc(state)
  let typed = Typed.land(state.live.typed, storage, remote)
  let rebuilt = typed.doc.blocks->Array.filter(block =>
    switch Doc.block(before, block.id) {
    | Some(old) => old.content != block.content || old.form != block.form
    | None => true
    }
  )
  rebuilt->Array.forEach(block => bump(state, block.id))
  state.live.typed = typed
  Live.sync(state.live)
  undismiss(state)
  rebuilt->Array.map(block => block.id)
}

let typed = (state: state) => Typed.typed(state.live.typed)

let liveOf = (state: state, section: Section.t) =>
  Live.make(~row=section, ~doc=Storage.read(section), ~rules=state.live.rules)

// The conflicts of the section, oldest first, as the host keeps them.
let conflicts = (state: state, list: array<Conflict.t>) => {
  state.conflicts =
    list->Array.map(conflict => {
      conflict,
      original: liveOf(state, conflict.original),
      local: liveOf(state, conflict.local),
    })
  let count = list->Array.length
  if state.at >= count {
    state.at = Math.Int.max(count - 1, 0)
  }
  if count == 0 {
    state.showing = false
  }
  state.version = None
}

let versionOf = (state: state, which: Conflict.which) =>
  state.conflicts
  ->Array.get(state.at)
  ->Option.map(shown =>
    switch which {
    | Original => shown.original
    | Local => shown.local
    }
  )

// What the host makes of a pasted file: the format, the value and the
// uses by slot of a new atom, or nothing when it takes no file of that
// kind.
type pasted = {format: string, value: JSON.t, uses: array<Doc.use>}
type paste = Browser.file => option<pasted>

// An atom whose rule has no editor and no pane enters the box. An atom
// whose format has no rule, or whose value its rule refuses, never does.
let entersOf = (rules: dict<Rule.t>): Edit.enters =>
  atom =>
    switch rules->Dict.get(atom.format) {
    | Some(rule) => !rule.editable && !rule.paned && rule.parses(atom.value)
    | None => false
    }

// Floating UI positions the box under an atom, above it when there is no
// room, and shifted to stay on screen.
module Floating = {
  type middleware
  type placed = {x: float, y: float}
  type options = {placement: string, strategy: string, middleware: array<middleware>}
  @module("@floating-ui/dom") external offset: int => middleware = "offset"
  @module("@floating-ui/dom") external flip: unit => middleware = "flip"
  @module("@floating-ui/dom") external shift: unit => middleware = "shift"
  @module("@floating-ui/dom")
  external computePosition: (Dom.element, Dom.element, options) => promise<placed> =
    "computePosition"
}

// A floater: whatever it holds, placed under an atom by Floating UI.
module Floater = {
  @react.component
  let make = (
    ~anchor: unit => option<Dom.element>,
    ~className: string,
    ~onKeyDown: option<ReactEvent.Keyboard.t => unit>=?,
    ~children,
  ) => {
    let floating = React.useRef(Nullable.null)
    let (placed, setPlaced) = React.useState(() => None)
    React.useLayoutEffectOnEveryRender(() => {
      switch (anchor(), floating.current->Nullable.toOption) {
      | (Some(atom), Some(box)) =>
        Floating.computePosition(
          atom,
          box,
          {
            placement: "bottom-start",
            strategy: "fixed",
            middleware: [Floating.offset(6), Floating.flip(), Floating.shift()],
          },
        )
        ->Promise.thenResolve(at =>
          if placed != Some((at.x, at.y)) {
            setPlaced(_ => Some((at.x, at.y)))
          }
        )
        ->ignore
      | _ => ()
      }
      None
    })
    let (x, y) = placed->Option.getOr((0., 0.))
    <div
      className
      ref={ReactDOM.Ref.domRef(floating)}
      ?onKeyDown
      style={{
        position: "fixed",
        left: Float.toString(x) ++ "px",
        top: Float.toString(y) ++ "px",
        // Opacity, not visibility: a hidden element cannot take the focus.
        opacity: placed == None ? "0" : "1",
      }}
      contentEditable=false
    >
      {children}
    </div>
  }
}

// An address over 48 characters shows its first 24 and its last 20.
let shortened = (href: string) =>
  href->String.length > 48
    ? href->String.slice(~start=0, ~end=24) ++ "…" ++ href->String.slice(~start=-20)
    : href

@get external valueOf: Dom.element => string = "value"
@get external relatedTarget: ReactEvent.Focus.t => Nullable.t<Browser.node> = "relatedTarget"

// The card of the link that holds the caret: its address, and Open, Edit
// and Remove. Edit swaps the address for a field. Enter writes the field,
// and Escape gives the old address back; either way `onBack` returns the
// focus to the text. The buttons keep the focus and the caret in the text.
module LinkCard = {
  @react.component
  let make = (
    ~href: string,
    ~onOpen: unit => unit,
    ~onWrite: string => unit,
    ~onRemove: unit => unit,
    ~onBack: unit => unit,
  ) => {
    let (editing, setEditing) = React.useState(() => false)
    let (draft, setDraft) = React.useState(() => href)
    let button = (label, onPress) =>
      <button
        type_="button"
        className="link-card__button"
        onMouseDown=ReactEvent.Mouse.preventDefault
        onClick={_ => onPress()}
      >
        {React.string(label)}
      </button>
    <>
      {editing
        ? <input
            className="link-card__field"
            value=draft
            autoFocus=true
            ariaLabel="Address"
            onChange={event => {
              let value = event->ReactEvent.Form.currentTarget->Obj.magic->valueOf
              setDraft(_ => value)
            }}
            onKeyDown={event =>
              switch event->ReactEvent.Keyboard.key {
              | "Enter" =>
                event->ReactEvent.Keyboard.preventDefault
                setEditing(_ => false)
                onWrite(draft->String.trim)
              | "Escape" =>
                event->ReactEvent.Keyboard.preventDefault
                event->ReactEvent.Keyboard.stopPropagation
                setEditing(_ => false)
                onBack()
              | _ => ()
              }}
          />
        : <span className="link-card__address" title=href> {React.string(shortened(href))} </span>}
      {button("Open", onOpen)}
      {button("Edit", () => {
        setDraft(_ => href)
        setEditing(_ => true)
      })}
      {button("Remove", onRemove)}
    </>
  }
}

@set external selectionStart: (Dom.element, int) => unit = "selectionStart"
@set external selectionEnd: (Dom.element, int) => unit = "selectionEnd"
@get external selectionAt: Dom.element => int = "selectionStart"

// The box: the atom's source as plain text, with the model's caret in it.
// Every keystroke is an act on the atom, and the atom follows it live.
// The arrows are the model's, so the edges of the source are its to
// decide; Escape leaves after the atom.
module Box = {
  @react.component
  let make = (
    ~text: string,
    ~offset: int,
    ~onChange: (string, int) => unit,
    ~onKey: string => bool,
    ~onBlur: unit => unit,
    ~readonly=false,
  ) => {
    let source = React.useRef(Nullable.null)
    // Focus after every layout effect has run, so the editor's own effect,
    // which places its selection, does not take the focus back.
    React.useEffect0(() => {
      source.current->Nullable.toOption->Option.forEach(Browser.focus)
      None
    })
    // The caret follows the model after every render.
    React.useLayoutEffectOnEveryRender(() => {
      source.current
      ->Nullable.toOption
      ->Option.forEach(node =>
        if node->selectionAt != offset {
          node->selectionStart(offset)
          node->selectionEnd(offset)
        }
      )
      None
    })
    let lines = text->String.split("\n")
    let longest = lines->Array.reduce(0, (widest, line) => Math.Int.max(widest, line->String.length))
    <textarea
      className="box__source"
      ref={ReactDOM.Ref.domRef(source)}
      value=text
      readOnly=readonly
      rows={Math.Int.max(3, lines->Array.length)}
      cols={Math.Int.min(96, Math.Int.max(48, longest + 2))}
      onChange={event => {
        let node = ReactEvent.Form.target(event)
        onChange(node["value"], node["selectionStart"])
      }}
      onKeyDown={event => {
        let plain =
          !(event->ReactEvent.Keyboard.shiftKey) &&
          !(event->ReactEvent.Keyboard.altKey) &&
          !(event->ReactEvent.Keyboard.metaKey) &&
          !(event->ReactEvent.Keyboard.ctrlKey)
        if plain && onKey(ReactEvent.Keyboard.key(event)) {
          ReactEvent.Keyboard.preventDefault(event)
        }
      }}
      onBlur={_ => onBlur()}
    />
  }
}

// An id for a block or an atom: four characters of base36, unique in the
// document and among the ids this mint handed out and the document has not
// taken yet, since a paste asks for several before any lands.
let alphabet = "0123456789abcdefghijklmnopqrstuvwxyz"

let fresh = (taken: string => bool) => {
  let handed = Set.make()
  let rec next = () => {
    let id =
      Array.fromInitializer(~length=4, _ =>
        alphabet->String.charAt((Math.random() *. 36.)->Float.toInt)
      )->Array.join("")
    if taken(id) || handed->Set.has(id) {
      next()
    } else {
      handed->Set.add(id)
      id
    }
  }
  next
}

// The block element holding a node and its id. A text node has no
// `closest`, so the climb starts at its parent. An editor keys its blocks'
// DOM ids with its prefix, so two editors on a page never share one.
let blockId = (node: Browser.node, ~prefix) => {
  let lead = "block-" ++ prefix
  (Browser.isText(node) ? node->Browser.parent->Nullable.toOption : Some(node))
  ->Option.flatMap(element => element->Browser.closest(`[id^='${lead}']`)->Nullable.toOption)
  ->Option.flatMap(block =>
    block
    ->Browser.attribute("id")
    ->Nullable.toOption
    ->Option.map(id => (block, id->String.slice(~start=lead->String.length)))
  )
}

// Whether a node is this editor's own, and not an editor's inside one of
// its atoms.
let owns = (root: Browser.node, node: Browser.node) =>
  root->Browser.contains(node) && Browser.editorAround(node) === Some(root)

// The model point of a DOM position, when it sits inside the editor.
let pointOf = (root: Browser.node, node: Browser.node, offset, ~prefix) =>
  Some(node)
  ->Option.filter(node => owns(root, node))
  ->Option.flatMap(node => blockId(node, ~prefix))
  ->Option.map(((block, id)) => {Doc.block: id, offset: Browser.offsetOf(block, node, offset)})

// This editor's block elements at or under a node, in document order.
let blocksUnder = (root: Browser.node, node: Browser.node, ~prefix) => {
  let lead = `[id^='block-${prefix}']`
  Browser.nodeType(node) != 1
    ? []
    : [node]
      ->Array.filter(node => node->Browser.matches(lead))
      ->Array.concat(node->Browser.queryAll(lead)->Browser.listed)
      ->Array.filter(block => owns(root, block))
}

// The end of a block element and its id.
let endIn = ((block, id)) => {Doc.block: id, offset: Browser.plainText(block)->String.length}

// A DOM position between blocks, where Chrome puts an end of a selection
// beside a table or in the gap above it. The earlier end of a selection
// is the start of the block after it, and the later end is the end of the
// block before it, so the selection holds the blocks the browser shows. A
// caret is the end of the block before it, as a click beside the last row
// of a table means.
let between = (root: Browser.node, node: Browser.node, offset, ~start, ~prefix) => {
  let kids = node->Browser.children->Browser.listed
  let blocks = kids => kids->Array.flatMap(kid => blocksUnder(root, kid, ~prefix))
  let after =
    blocks(kids->Array.slice(~start=offset))
    ->Array.get(0)
    ->Option.flatMap(block => blockId(block, ~prefix))
    ->Option.map(((_, id)) => {Doc.block: id, offset: 0})
  let before =
    blocks(kids->Array.slice(~start=0, ~end=offset))
    ->Array.at(-1)
    ->Option.flatMap(block => blockId(block, ~prefix))
    ->Option.map(endIn)
  start ? after->Option.orElse(before) : before->Option.orElse(after)
}

// The model point of an end of the DOM selection. `start` says whether it
// is the earlier end.
let endOf = (root: Browser.node, node: Browser.node, offset, ~start, ~prefix) =>
  switch pointOf(root, node, offset, ~prefix) {
  | Some(point) => Some(point)
  | None if owns(root, node) => between(root, node, offset, ~start, ~prefix)
  | None => None
  }

// The DOM selection as two model points, when it sits inside the editor.
let selected = (root: Browser.node, ~prefix): option<(Doc.point, Doc.point)> =>
  switch Browser.selectionIn(root)->Nullable.toOption {
  | None => None
  | Some(selection) =>
    let first = Browser.anchorFirst(selection)
    let point = (node, offset, ~start) =>
      node
      ->Nullable.toOption
      ->Option.flatMap(node => endOf(root, node, offset, ~start, ~prefix))
    switch (
      point(
        selection->Browser.anchorNode,
        selection->Browser.anchorOffset,
        ~start=first && !Browser.collapsed(selection),
      ),
      point(selection->Browser.focusNode, selection->Browser.focusOffset, ~start=!first),
    ) {
    | (Some(anchor), Some(focus)) => Some((anchor, focus))
    | _ => None
    }
  }

// A DOM caret outside every block, such as the one an edit leaves when it
// removes the block that held it. It reads as a point of the model, but a
// letter typed there lands in no block.
let loose = (root: Browser.node, ~prefix) =>
  switch Browser.selectionIn(root)->Nullable.toOption {
  | Some(selection) if Browser.collapsed(selection) =>
    selection
    ->Browser.anchorNode
    ->Nullable.toOption
    ->Option.flatMap(node => pointOf(root, node, selection->Browser.anchorOffset, ~prefix))
    ->Option.isNone
  | _ => false
  }

let same = (a: option<(Doc.point, Doc.point)>, selection: option<Doc.selection>) =>
  switch (a, selection) {
  | (Some((anchor, focus)), Some(model)) => anchor == model.anchor && focus == model.focus
  | (None, None) => true
  | _ => false
  }

// The element of a block, wherever it sits under the root: an item is
// inside its list.
let blockElement = (root: Browser.node, id: Doc.id, ~prefix) => {
  let dom = "block-" ++ prefix ++ id
  root
  ->Browser.queryAll(`[id="${dom}"]`)
  ->Browser.listed
  ->Array.find(block => owns(root, block))
}

// Whether the DOM of each block a selection reads still holds the model's
// text. Inside a shadow root, Chrome fires `selectionchange` after an input
// is read back and before the redraw, so its offsets count text the model
// no longer holds.
let shows = (root: Browser.node, doc: Doc.t, points: array<Doc.point>, ~prefix) =>
  points->Array.every(point =>
    switch (blockElement(root, point.block, ~prefix), Doc.block(doc, point.block)) {
    | (Some(element), Some(block)) => Browser.plainText(element) == block.content.text
    | _ => false
    }
  )

// Puts the DOM selection on the model's.
let place = (root: Browser.node, {anchor, focus}: Doc.selection, selection, ~prefix) => {
  let at = (point: Doc.point) =>
    blockElement(root, point.block, ~prefix)->Option.map(block =>
      Browser.pointAt(block, point.offset)
    )
  switch (at(anchor), at(focus)) {
  | (Some((a, ao)), Some((f, fo))) => selection->Browser.place(a, ao, f, fo)
  | _ => ()
  }
}

let across = (doc: Doc.t) =>
  switch doc.selection {
  | Some({anchor, focus}) => anchor.block != focus.block
  | None => false
  }

let caretAt = (doc: Doc.t, ~atStart) =>
  switch doc.selection {
  | Some({anchor, focus}) if anchor == focus =>
    atStart
      ? focus.offset == 0
      : Doc.block(doc, focus.block)
        ->Option.map(block => focus.offset == block.content.text->String.length)
        ->Option.getOr(false)
  | _ => false
  }

// A link holds the start of its mark in `data-link`, so the card finds it
// in its block. A code span that a host's mark names takes the mark's
// classes.
let wrap = (kind: Doc.kind, inner: React.element, ~linkStart, ~codeClass=?) =>
  switch kind {
  | Bold => <strong> {inner} </strong>
  | Italic => <em> {inner} </em>
  | Code => <code className=?codeClass> {inner} </code>
  | Link(href) =>
    ReactDOM.createElement(
      "a",
      ~props=Obj.magic({"href": href, "data-link": Int.toString(linkStart)}),
      [inner],
    )
  | Ref(_) => inner
  }

// An atom: the atom a reference names, drawn by its rule, and never edited
// by the browser. `data-atom` holds the reference's characters, so the atom
// counts as them. An atom whose format has no rule shows as missing, with
// the format's name, and a reference to no atom draws as missing too. An
// atom whose value its rule refuses shows as invalid. A mouse down opens
// it, and with Shift extends the selection to it. The atom observes its own
// reads, so a new value, use or placement draws it again and leaves its
// block alone.
module Atom = {
  @react.component
  let make = (
    ~id: Doc.id,
    ~text: string,
    ~live: Live.t,
    ~display: bool,
    ~onOpen: (Doc.id, ~extend: bool) => unit,
    ~editorOf: option<(Rule.atom, ~display: bool) => option<React.element>>=?,
    ~version: option<Conflict.which>=?,
  ) => {
    TiliaReact.useTilia()
    let atom = live.atoms->Dict.get(id)
    let editor = switch (editorOf, atom) {
    | (Some(editorOf), Some(atom)) => editorOf(atom, ~display)
    | _ => None
    }
    let drawn = switch (editor, atom) {
    | (Some(editor), _) => editor
    | (None, Some(atom)) =>
      switch live.rules->Dict.get(atom.format) {
      | Some(rule) => rule.render(atom, ~display)
      | None => <span className="atom__missing"> {React.string(atom.format)} </span>
      }
    | (None, None) => <span className="atom__missing"> {React.string(text)} </span>
    }
    // The data attributes are set on the node: JSX types no `data-` prop.
    // A version's atom takes other names, so that nothing looking for the
    // section's atoms finds it.
    let tagged = ReactDOM.Ref.callbackDomRef(node => {
      node
      ->Nullable.toOption
      ->Option.forEach(node =>
        switch version {
        | Some(which) =>
          node->Browser.setAttribute("data-version", Conflict.key(which))
          node->Browser.setAttribute("data-version-ref", id)
        | None =>
          node->Browser.setAttribute("data-atom", text)
          node->Browser.setAttribute("data-ref", id)
        }
      )
      None
    })
    // A zero-width space on each side: Chrome's scaffolding for a caret
    // beside an atom, which the browser bindings count as nothing.
    <>
      {React.string(Browser.zwsp)}
      <span
        className={display ? "atom atom--display" : "atom"}
        contentEditable=false
        ref=tagged
        onMouseDown={event =>
          // An atom drawn as its editor leaves its mouse down to the editor.
          if editor == None {
            ReactEvent.Mouse.preventDefault(event)
            onOpen(id, ~extend=ReactEvent.Mouse.shiftKey(event))
          }}
      >
        {drawn}
      </span>
      {React.string(Browser.zwsp)}
    </>
  }
}

// A field of a block's text, such as a callout's author or a code block's
// language. An empty one holds a zero-width space, which counts as nothing,
// so the caret stands inside it, before the placeholder its `--empty` class
// draws.
module Field = {
  @react.component
  let make = (~className, ~text) =>
    text == ""
      ? <span className={`${className} ${className}--empty`}> {React.string(Browser.zwsp)} </span>
      : <span className> {React.string(text)} </span>
}

// The newline between a callout's author and its date, drawn as a dot, or
// between a code block's language and its code, drawn as a line break. It
// counts as the one character it stands for, as an atom counts as its
// reference, so the browser hands the text back as the model holds it.
module Separator = {
  @react.component
  let make = (~className="callout__separator", ~shown=" · ") => {
    let tagged = ReactDOM.Ref.callbackDomRef(node => {
      node
      ->Nullable.toOption
      ->Option.forEach(node => node->Browser.setAttribute("data-atom", Fields.separator))
      None
    })
    <>
      {React.string(Browser.zwsp)}
      <span className contentEditable=false ref=tagged> {React.string(shown)} </span>
      {React.string(Browser.zwsp)}
    </>
  }
}

// The mark at the start of every cell but the first of a row. It draws
// nothing and counts as the newline that parts two cells.
module CellEdge = {
  @react.component
  let make = () => {
    let tagged = ReactDOM.Ref.callbackDomRef(node => {
      node
      ->Nullable.toOption
      ->Option.forEach(node => {
        node->Browser.setAttribute("data-atom", Fields.separator)
        node->Browser.setAttribute("data-cell", "")
      })
      None
    })
    <span contentEditable=false ref=tagged />
  }
}

let alignStyle = (align: option<Doc.align>): option<ReactDOM.Style.t> =>
  switch align {
  | Some(Left) => Some({textAlign: "left"})
  | Some(Right) => Some({textAlign: "right"})
  | Some(Center) => Some({textAlign: "center"})
  | Some(Natural) | None => None
  }

// The box of a task, drawn before its text. It counts as nothing, as a
// separator counts as its character, and a click ticks the task.
module TaskBox = {
  @react.component
  let make = (~done, ~onTick: option<unit => unit>=?) => {
    let tagged = ReactDOM.Ref.callbackDomRef(node => {
      node->Nullable.toOption->Option.forEach(node => node->Browser.setAttribute("data-atom", ""))
      None
    })
    <>
      <span
        className={done ? "task__box task__box--done" : "task__box"}
        contentEditable=false
        ref=tagged
        onMouseDown={event => event->ReactEvent.Mouse.preventDefault}
        onClick={_ => onTick->Option.forEach(tick => tick())}
      />
      {React.string(Browser.zwsp)}
    </>
  }
}

// What a host answers for a code block: its code as HTML, whose text is the
// code character for character, and attributes for its `<pre>`.
type highlighted = {html?: string, attributes?: dict<string>}

// A host's highlighter. `before` and `after` are the languages of the code
// blocks directly before and after this one, when they are code blocks.
type highlight = (
  ~language: string,
  ~code: string,
  ~before: option<string>,
  ~after: option<string>,
) => option<highlighted>

// The languages of the code blocks around each code block, by id.
let codeAround = (blocks: array<Doc.block>) => {
  let languageAt = index =>
    blocks
    ->Array.get(index)
    ->Option.filter(Doc.isCode)
    ->Option.map(block => Code.parts(block.content.text).language)
  let around = Dict.make()
  blocks->Array.forEachWithIndex((block, index) =>
    if Doc.isCode(block) {
      around->Dict.set(block.id, (languageAt(index - 1), languageAt(index + 1)))
    }
  )
  around
}

// A code block: its language over its code, in a `<pre>`. The host's
// attributes go on the `<pre>`, its class after `code`, and its id never.
// Read-only, the host's HTML takes the place of the code. Editable, the
// code stays plain text for the browser to edit, and the HTML draws in a
// layer over it that counts as nothing. The layer starts with the language
// line, hidden, so its lines wrap as the code's do. Its attributes are
// props, not set by a ref, so the server draws them too.
module CodeBlock = {
  @react.component
  let make = (
    ~id: string,
    ~text: string,
    ~editable: bool,
    ~highlight: option<highlight>=?,
    ~before: option<string>=?,
    ~after: option<string>=?,
  ) => {
    let {language, code} = Code.parts(text)
    let answer =
      highlight->Option.flatMap(highlight => highlight(~language, ~code, ~before, ~after))
    let html = answer->Option.flatMap(answer => answer.html)
    let attributes = answer->Option.flatMap(answer => answer.attributes)->Option.getOr(Dict.make())
    let props = Dict.make()
    attributes->Dict.forEachWithKey((value, key) =>
      switch key {
      | "id" | "class" => ()
      | _ => props->Dict.set(key, value)
      }
    )
    props->Dict.set("id", id)
    props->Dict.set(
      "className",
      switch attributes->Dict.get("class") {
      | Some(added) if added != "" => "code " ++ added
      | _ => "code"
      },
    )
    let language = <Field className="code__language" text=language />
    let coloured = html =>
      <span className="code__text" dangerouslySetInnerHTML={{"__html": html}} />
    // A last line that is empty draws only with a line break after it,
    // which counts as nothing.
    let last = code == "" || code->String.endsWith("\n") ? <br /> : React.null
    let separator = <Separator className="code__separator" shown="\n" />
    let children = switch (html, editable) {
    | (None, _) => [language, separator, React.string(code), last]
    | (Some(html), false) => [language, separator, coloured(html), last]
    | (Some(html), true) =>
      props->Dict.set("data-highlighted", "")
      let layer = ReactDOM.createElement(
        "span",
        ~props=Obj.magic({
          "className": "code__layer",
          "contentEditable": false,
          "inert": true,
          "aria-hidden": true,
          "data-atom": "",
        }),
        [
          <span className="code__line" style={{visibility: "hidden"}}>
            {language}
            {React.string("\n")}
          </span>,
          coloured(html),
        ],
      )
      [language, separator, React.string(code), last, layer]
    }
    ReactDOM.createElement("pre", ~props=Obj.magic(props), children)
  }
  // Its props hold only strings and the host's function, so an edit in
  // another block leaves it as it is.
  let make = React.memo(make)
}

// What a block draws beside its text, which counts as nothing: no caret
// enters it, and the text read back holds none of it. A page the person
// may only read draws it bare.
let chrome = (inner: React.element, ~editable) =>
  editable
    ? ReactDOM.createElement(
        "span",
        ~props=Obj.magic({"data-atom": "", "contentEditable": false}),
        [inner],
      )
    : inner

// The number of a footnote. It observes its own read, so a new number
// draws it again and leaves its block alone.
module FootnoteNumber = {
  @react.component
  let make = (~footnotes: dict<Veils.footnote>, ~label: string) => {
    TiliaReact.useTilia()
    footnotes
    ->Dict.get(label)
    ->Option.mapOr(React.null, footnote => React.string(Int.toString(footnote.number)))
  }
}

// One block, as the element its form calls for: a paragraph, a heading at
// its level, a list item, a task with its box, a display holding its atom, or the byline of a
// callout's start, its author and its date, or a code block, its language
// over its code, or a row of a table. The id on the element is what the
// selection resolves to. A bare block is a plain span. A whole block the
// selection holds carries `data-selected`, and so does each selected cell
// of a row: `cells` holds their first and last column.
type carrying = {id: Doc.id, ids: array<Doc.id>, x: float, y: float, grabX: float, grabY: float, width: float}

// The menu a click on a grip opens: a row's, or a column's with the row its
// cell is in.
type menu = Rows(Doc.id) | Columns(Doc.id, int)

module Block = {
  @react.component
  let make = (
    ~block: Doc.block,
    ~live: Live.t,
    ~onOpen: (Doc.id, ~extend: bool) => unit,
    ~held=false,
    ~editorOf: option<(Rule.atom, ~display: bool) => option<React.element>>=?,
    ~version: option<Conflict.which>=?,
    ~prefix="",
    ~bare=false,
    ~aligns: array<Doc.align>=[],
    ~cells: option<(int, int)>=?,
    ~onTick: option<Doc.id => unit>=?,
    ~onHold: option<(Doc.id, ~extend: bool) => unit>=?,
    ~editable=true,
    ~highlight: option<highlight>=?,
    ~around: option<(option<string>, option<string>)>=?,
    ~carets: array<int>=[],
    ~marks: array<ViewBlocks.mark>=[],
  ) => {
    let id = switch version {
    | Some(which) => `version-${Conflict.key(which)}-${block.id}`
    | None => "block-" ++ prefix ++ block.id
    }
    let footnotes = live.footnotes
    // The labels whose reference this block drew: the first reference to a
    // label in the document takes the id its definition links back to.
    let seen = Set.make()
    let firstOf = label =>
      version == None &&
      !(seen->Set.has(label)) &&
      footnotes->Dict.get(label)->Option.mapOr(false, footnote => footnote.first == block.id)
    // A reference drawn folded is its number, a link to its definition.
    let referenceOf = (source: string, label: string, ~shown) =>
      if shown {
        <span className="veil"> {React.string(source)} </span>
      } else {
        let first = firstOf(label)
        seen->Set.add(label)
        // The props are objects, not JSX, so the attributes keep this order.
        let href = "#fn-" ++ prefix ++ label
        let link = ReactDOM.createElement(
          "a",
          ~props=first
            ? {"href": href, "id": "fnref-" ++ prefix ++ label}->Obj.magic
            : {"href": href}->Obj.magic,
          [<FootnoteNumber footnotes label />],
        )
        let props = editable
          ? {"className": "footnote-ref", "data-atom": source, "contentEditable": false}->Obj.magic
          : {"className": "footnote-ref"}->Obj.magic
        ReactDOM.createElement("sup", ~props, [link])
      }
    // `base` is the offset of the content in the block's text, which a
    // caret counts in.
    let innerOf = (content: Doc.text, ~base=0) => {
      let pieces = Runs.segments(content)
      let references =
        Veils.references(content)->Array.filter(reference => footnotes->Dict.has(reference.label))
      let marked = Veils.marked(content, ~marks)
      let shown = (start, stop) => Veils.touched(carets, ~start=base + start, ~stop=base + stop)
      let at = ref(0)
      // The text of a piece from `start`, with its references.
      let referenced = (text, ~start) => {
        let stop = start + text->String.length
        switch references->Array.filter(found => found.start >= start && found.stop <= stop) {
        | [] => React.string(text)
        | inside =>
          let drawn = []
          let from = ref(start)
          inside->Array.forEach(found => {
            drawn->Array.push(
              React.string(
                text->String.slice(~start=from.contents - start, ~end=found.start - start),
              ),
            )
            let source = text->String.slice(~start=found.start - start, ~end=found.stop - start)
            drawn->Array.push(
              referenceOf(source, found.label, ~shown=shown(found.start, found.stop)),
            )
            from := found.stop
          })
          drawn->Array.push(React.string(text->String.slice(~start=from.contents - start)))
          drawn
          ->Array.mapWithIndex((piece, index) =>
            <React.Fragment key={Int.toString(index)}> {piece} </React.Fragment>
          )
          ->React.array
        }
      }
      // The text of a piece of a marked code span from `start`. The part of
      // its fold that the piece holds draws folded, as an element that
      // counts as its characters, or as text while a caret touches the span.
      let folded = (text, ~start, ~span: Veils.marked) => {
        let cut = Math.Int.max(0, Math.Int.min(text->String.length, span.start + span.fold - start))
        let source = text->String.slice(~start=0, ~end=cut)
        let fold = switch source {
        | "" => React.null
        | _ if shown(span.start, span.stop) =>
          <span className="veil"> {React.string(source)} </span>
        | _ if editable =>
          ReactDOM.createElement(
            "span",
            ~props=Obj.magic({"data-atom": source, "contentEditable": false}),
            [],
          )
        | _ => React.null
        }
        <>
          {fold}
          {React.string(text->String.slice(~start=cut))}
        </>
      }
      pieces->Array.length == 0
        ? <br />
        : pieces
          ->Array.mapWithIndex(((text, kinds), index) => {
            let start = at.contents
            at := start + text->String.length
            let reference = kinds->Array.findMap(kind =>
              switch kind {
              | Ref(id) => Some(id)
              | _ => None
              }
            )
            let span = marked->Array.find(span => span.start <= start && start < span.stop)
            let core = switch (reference, span) {
            | (Some(ref), _) =>
              <Atom id=ref text live display={block.form == Display} onOpen ?editorOf ?version />
            | (None, Some(span)) => folded(text, ~start, ~span)
            | (None, None) => referenced(text, ~start)
            }
            let codeClass = span->Option.map(span => span.className)
            let linkStart =
              base +
              content.marks
              ->Array.find(mark =>
                Runs.isLink(mark.kind) && mark.start <= start && start < mark.stop
              )
              ->Option.mapOr(start, mark => mark.start)
            <React.Fragment key={Int.toString(index)}>
              {kinds
              ->Array.toReversed
              ->Array.reduce(core, (inner, kind) => wrap(kind, inner, ~linkStart, ~codeClass?))}
            </React.Fragment>
          })
          ->React.array
    }
    let inner = innerOf(block.content)
    // A last line that is empty draws only with a line break after it,
    // which counts as nothing.
    let inner =
      Behavior.breaks(block.form) && block.content.text->String.endsWith("\n")
        ? <>
            {inner}
            <br />
          </>
        : inner
    let selected = held =>
      ReactDOM.Ref.callbackDomRef(node => {
        node
        ->Nullable.toOption
        ->Option.forEach(node =>
          held
            ? node->Browser.setAttribute("data-selected", "")
            : node->Browser.removeAttribute("data-selected")
        )
        None
      })
    let picked = index =>
      cells->Option.mapOr(false, ((left, right)) => index >= left && index <= right)
    switch block.form {
    | _ if bare => <span id> {inner} </span>
    | Table(_) | Row =>
      // An empty cell holds a zero-width space, so it has a place for the
      // caret, which the bindings count as nothing.
      let base = ref(0)
      let cells =
        Table.parts(block.content)
        ->Array.mapWithIndex((cell, index) => {
          let start = base.contents
          base := start + cell.text->String.length + 1
          let key = Int.toString(index)
          let align = alignStyle(aligns->Array.get(index))
          // A host's white space, such as `nowrap`, would drop the spaces
          // the person types.
          let style = editable
            ? Some({...align->Option.getOr({}), whiteSpace: "pre-wrap"})
            : align
          let body =
            <>
              {index > 0 ? <CellEdge /> : React.null}
              {cell.text == "" ? React.string(Browser.zwsp) : React.null}
              {innerOf(cell, ~base=start)}
            </>
          let ref = selected(picked(index))
          Doc.isHeader(block) ? <th key ?style ref> {body} </th> : <td key ?style ref> {body} </td>
        })
        ->React.array
      <tr id> {cells} </tr>
    | Callout(_) =>
      let {author, date} = Callout.parts(block.content.text)
      <p id className="callout__byline">
        <Field className="callout__author" text=author />
        <Separator />
        <Field className="callout__date" text=date />
      </p>
    | Code(_) =>
      let (before, after) = around->Option.getOr((None, None))
      <CodeBlock id text=block.content.text editable ?highlight ?before ?after />
    | Paragraph => <p id> {inner} </p>
    | Heading(1) => <h1 id> {inner} </h1>
    | Heading(2) => <h2 id> {inner} </h2>
    | Heading(_) => <h3 id> {inner} </h3>
    | Item => <li id> {inner} </li>
    | Task(done) | Numbered({box: Some(done)}) =>
      <li id className={done ? "task task--done" : "task"}>
        <TaskBox done onTick=?{onTick->Option.map(tick => () => tick(block.id))} />
        {inner}
      </li>
    | Numbered({box: None}) => <li id> {inner} </li>
    // A definition draws its number before its text and a link back to its
    // first reference after it, when a reference names it.
    | Footnote(label) =>
      let numbered = footnotes->Dict.has(label)
      <div id>
        <div className="footnote" id={"fn-" ++ prefix ++ label}>
          {numbered
            ? chrome(
                <>
                  <span className="footnote__number">
                    <FootnoteNumber footnotes label />
                  </span>
                  {React.string(" ")}
                </>,
                ~editable,
              )
            : React.null}
          {inner}
          {numbered
            ? chrome(
                <>
                  {React.string(" ")}
                  {ReactDOM.createElement(
                    "a",
                    ~props=Obj.magic({
                      "href": "#fnref-" ++ prefix ++ label,
                      "className": "footnote__back",
                    }),
                    [React.string("↩")],
                  )}
                </>,
                ~editable,
              )
            : React.null}
        </div>
      </div>
    // A display block holds a drawing, which may hold a list or a callout:
    // a paragraph cannot.
    | Display => <div id className="display" ref={selected(held)}> {inner} </div>
    // A rule holds no text. The line break gives the browser a place for
    // the caret, which an empty element does not have.
    | Rule =>
      <div
        id
        className="rule"
        ref={selected(held)}
        onMouseDown=?{onHold->Option.map(hold =>
          event => {
            ReactEvent.Mouse.preventDefault(event)
            hold(block.id, ~extend=ReactEvent.Mouse.shiftKey(event))
          }
        )}
      >
        <br />
      </div>
    }
  }
}

// Whether the caret sits right after an atom, or right before one.
let besideAtom = (doc: Doc.t, ~after) =>
  switch doc.selection {
  | Some({anchor, focus}) if anchor == focus =>
    Doc.block(doc, focus.block)
    ->Option.flatMap(block =>
      after
        ? Runs.refEnding(block.content, focus.offset)
        : Runs.refStarting(block.content, focus.offset)
    )
    ->Option.isSome
  | _ => false
  }

// Whether a selection inside one block covers part of an atom.
let overAtom = (doc: Doc.t) =>
  switch doc.selection {
  | Some({anchor, focus}) if anchor != focus && anchor.block == focus.block =>
    Doc.block(doc, focus.block)
    ->Option.map(block => {
      let (from, to) =
        anchor.offset < focus.offset ? (anchor.offset, focus.offset) : (focus.offset, anchor.offset)
      block.content.marks->Array.some(mark =>
        Runs.isRef(mark.kind) && mark.start < to && mark.stop > from
      )
    })
    ->Option.getOr(false)
  | _ => false
  }

// The blocks in order, consecutive items and tasks gathered into one list,
// consecutive numbered items into another, and a header gathered with its
// rows.
let grouped = (blocks: array<Doc.block>): array<array<Doc.block>> => {
  let out: array<array<Doc.block>> = []
  blocks->Array.forEach(block => {
    switch (block.form, out->Array.get(out->Array.length - 1)) {
    | (form, Some(group))
      if Doc.isListed(form) &&
      Doc.isListed((group->Array.getUnsafe(0)).form) &&
      Doc.isNumbered(form) == Doc.isNumbered((group->Array.getUnsafe(0)).form) =>
      group->Array.push(block)
    | (Row, Some(group)) if Doc.isTable(group->Array.getUnsafe(0)) => group->Array.push(block)
    | _ => out->Array.push([block])
    }
  })
  out
}

// The blocks in order, each callout's start gathered with its blocks.
type segment = Plain(array<Doc.block>) | Framed(Doc.block, array<Doc.block>)

let segments = (blocks: array<Doc.block>): array<segment> => {
  let out: array<segment> = []
  blocks->Array.forEach(block =>
    switch out->Array.at(-1) {
    | _ if Doc.isStart(block) => out->Array.push(Framed(block, []))
    | Some(Framed(_, inside)) if Doc.isIn(block) => inside->Array.push(block)
    | Some(Plain(plain)) => plain->Array.push(block)
    | _ => out->Array.push(Plain([block]))
    }
  )
  out
}

// Whether the caret sits in a callout's start or a code block, in a code
// block, or in a callout's start or blocks.
let inStart = (doc: Doc.t) =>
  doc.selection->Option.mapOr(false, ({focus}) =>
    Doc.block(doc, focus.block)->Option.mapOr(false, Doc.isPlain)
  )
let inCode = (doc: Doc.t) =>
  doc.selection->Option.mapOr(false, ({focus}) =>
    Doc.block(doc, focus.block)->Option.mapOr(false, Doc.isCode)
  )
let inCallout = (doc: Doc.t) =>
  doc.selection->Option.mapOr(false, ({focus}) =>
    Doc.block(doc, focus.block)->Option.mapOr(false, block => Doc.isStart(block) || Doc.isIn(block))
  )
let inTable = (doc: Doc.t) => Edit.inTable(doc) != None

// Whether Tab makes a table of the line the caret ends.
let unfinishedLine = (doc: Doc.t) =>
  switch doc.selection {
  | Some({anchor, focus}) if anchor == focus =>
    Shortcut.unfinished(doc, ~block=focus.block, ~caret=focus.offset) != None
  | _ => false
  }

// Whether the caret stands at the edge of a cell, where nothing may join.
let atCellEdge = (doc: Doc.t, ~atStart) =>
  switch doc.selection {
  | Some({anchor, focus}) if anchor == focus && inTable(doc) =>
    Doc.block(doc, focus.block)->Option.mapOr(false, block => {
      let cell = Table.at(block.content.text, focus.offset)
      focus.offset == (atStart ? cell.start : cell.stop)
    })
  | _ => false
  }

// The versions of one entry, drawn above it in the flow and outside the
// editing: Before and Your edit side by side, each as the editor draws that
// entry, or "removed" where a version does not hold it. A version that
// equals Before says so, and so does the section's entry below. Your edit
// carries a merge button when the host's merge offers a value.
module Versions = {
  @react.component
  let make = (
    ~entry: Conflict.entry,
    ~shown: shown,
    ~list: bool,
    ~offered: option<Conflict.entry>,
    ~onMerge: Conflict.entry => unit,
    ~onOpen: (Conflict.which, Doc.id) => unit,
  ) => {
    let id = Conflict.idOf(entry)
    let removed = <span className="versions__removed"> {React.string("removed")} </span>
    let drawn = (which: Conflict.which) => {
      let live = switch which {
      | Original => shown.original
      | Local => shown.local
      }
      let onOpen = (id, ~extend as _) => onOpen(which, id)
      switch entry {
      | Block({values}) =>
        let held = switch which {
        | Original => values.original
        | Local => values.local
        }
        switch (held, Doc.block(live.typed.doc, id)) {
        | (Some(_), Some(block)) => <Block block live onOpen version=which />
        | _ => removed
        }
      | Atom({values}) =>
        let held = switch which {
        | Original => values.original
        | Local => values.local
        }
        switch held {
        | Some(_) => <Atom id text={`{{${id}}}`} live display=false onOpen version=which />
        | None => removed
        }
      }
    }
    let side = (which: Conflict.which) =>
      <div
        className="versions__version"
        key={Conflict.key(which)}
        ref={ReactDOM.Ref.callbackDomRef(node => {
          node
          ->Nullable.toOption
          ->Option.forEach(node => node->Browser.setAttribute("data-which", Conflict.key(which)))
          None
        })}
      >
        <span className="versions__label"> {React.string(Conflict.label(which))} </span>
        {which == Local && Conflict.localEqualsOriginal(entry)
          ? <span className="versions__equals"> {React.string("equals Before")} </span>
          : React.null}
        <div className="versions__content"> {drawn(which)} </div>
        {switch (which, offered) {
        | (Local, Some(merged)) =>
          <button
            type_="button"
            className="versions__merge"
            onMouseDown={ReactEvent.Mouse.preventDefault}
            onClick={_ => onMerge(merged)}
          >
            {React.string("merge")}
          </button>
        | _ => React.null
        }}
      </div>
    let inner =
      <>
        <div className="versions__pair">
          {side(Original)}
          {side(Local)}
        </div>
        {switch Conflict.currentEquals(entry) {
        | Some(which) =>
          <p className="versions__current"> {React.string("equals " ++ Conflict.label(which))} </p>
        | None => React.null
        }}
      </>
    let tag = ReactDOM.Ref.callbackDomRef(node => {
      node
      ->Nullable.toOption
      ->Option.forEach(node =>
        node->Browser.setAttribute("data-entry", `${Conflict.kindOf(entry)}:${id}`)
      )
      None
    })
    list
      ? <li className="versions" contentEditable=false ref=tag> {inner} </li>
      : <div className="versions" contentEditable=false ref=tag> {inner} </div>
  }
}

// A block the section does not hold, in the place a version gives it.
let removedAt = (id: Doc.id, ~list) => {
  let tag = ReactDOM.Ref.callbackDomRef(node => {
    node->Nullable.toOption->Option.forEach(node => node->Browser.setAttribute("data-removed", id))
    None
  })
  let text = React.string("removed")
  list
    ? <li key={"removed-" ++ id} className="removed" contentEditable=false ref=tag> {text} </li>
    : <div key={"removed-" ++ id} className="removed" contentEditable=false ref=tag> {text} </div>
}

type native = {
  beforeInput: Browser.event => unit,
  input: Browser.event => unit,
  paste: Browser.event => unit,
  copy: Browser.event => unit,
  cut: Browser.event => unit,
  selection: Browser.event => unit,
}

// The two halves Enter cuts in a block editor, each written back as
// markdown.
type halves = {before: string, after: string}

// A block editor: the element its root draws as, and what it tells its
// host. `onEdit` hears the document after each act, and `write` gives the
// markdown of a document.
type block = {
  tag: string,
  onEnter: halves => unit,
  onBackspaceAtStart: unit => unit,
  onLeave: unit => unit,
  onEdit: Doc.t => unit,
  write: Doc.t => string,
}

// The markdown of one block of a block editor.
let markdownOf = (doc: Doc.t, block: Doc.block) => Storage.writeBlock({...doc, blocks: [block]})

// The DOM caret goes on the model's before the focus: a root focused with
// no caret in it takes one at its start and scrolls there.
let focusOn = (root: Browser.node, doc: Doc.t, ~prefix) => {
  switch (doc.selection, Browser.selectionIn(root)->Nullable.toOption) {
  | (Some(model), Some(selection)) => place(root, model, selection, ~prefix)
  | _ => ()
  }
  root->Browser.focusStill
}

@react.component
let make = (
  ~state: state,
  ~storage: Section.storage,
  ~mint: option<unit => string>=?,
  ~mintAtom: option<unit => string>=?,
  ~paste: option<paste>=?,
  ~merge: Conflict.merge=Conflict.none,
  ~onDone: unit => unit=() => (),
  ~editable: bool=true,
  ~paneAt: option<Dom.element>=?,
  ~onFollow: option<string => unit>=?,
  ~block as lone: option<block>=?,
  ~prefix="",
  ~highlight: option<highlight>=?,
) => {
  TiliaReact.useTilia()
  let kinds = state.blocks.kinds->Option.getOr([])
  // The start whose label shows the host's kinds to choose from.
  let (choosing, setChoosing) = React.useState(() => None)
  let own = React.useMemo0(() =>
    fresh(id => Doc.block(doc(state), id)->Option.isSome || doc(state).atoms->Dict.has(id))
  )
  let mint = mint->Option.getOr(own)
  let mintAtom = mintAtom->Option.getOr(own)
  let root = React.useRef(Nullable.null)
  let frame = React.useRef(Nullable.null)
  let grip = React.useRef(Nullable.null)
  let gutter = React.useRef(Nullable.null)
  let line = React.useRef(Nullable.null)
  let ghost = React.useRef(Nullable.null)
  // The carried elements, drawn faint while a drag runs.
  let faint = React.useRef([])
  // The block the mouse last moved over or the caret last went to, and
  // whether typing hid its grip.
  let (target, setTarget) = React.useState(() => None)
  let (typing, setTyping) = React.useState(() => false)
  // The drag of a grip: the block it carries, the blocks that go with it,
  // the pointer, the point of the block it took hold of, and the block's
  // width.
  let (carrying, setCarrying) = React.useState((): option<carrying> => None)
  let carried = carrying->Option.map(carrying => carrying.id)
  let (landing, setLanding) = React.useState(() => None)
  // The row and the column of the cell the mouse last moved over or the
  // caret last went to.
  let (column, setColumn) = React.useState((): option<(Doc.id, int)> => None)
  let columnGrip = React.useRef(Nullable.null)
  let (menu, setMenu) = React.useState((): option<menu> => None)
  let menuElement = React.useRef(Nullable.null)
  let lastMove = React.useRef(None)
  let ending = React.useRef(() => ())
  let enters = entersOf(state.live.rules)
  let apply = (~shows=?, edit) => {
    act(state, storage, edit, ~shows?)
    lone->Option.forEach(host => host.onEdit(doc(state)))
  }
  let move = way => {
    travel(state, storage, way)
    lone->Option.forEach(host => host.onEdit(doc(state)))
  }
  let pasteText = text =>
    apply(~shows=false, doc =>
      Clipboard.paste(
        doc,
        text,
        ~blocks=[ViewBlocks.core(state.blocks)],
        ~mint=count => Array.fromInitializer(~length=count, _ => mint()),
        ~mintAtoms=count => Array.fromInitializer(~length=count, _ => mintAtom()),
      )
    )
  let selected = root => selected(root, ~prefix)
  let place = (root, model, selection) => place(root, model, selection, ~prefix)
  let blockId = node => blockId(node, ~prefix)

  // Puts the model's caret right after the atom.
  let after = (id: Doc.id) =>
    doc(state).blocks->Array.forEach(block =>
      block.content.marks->Array.forEach(mark =>
        if mark.kind == Ref(id) {
          let point = {Doc.block: block.id, offset: mark.stop}
          apply(doc => Edit.select(doc, ~anchor=point, ~focus=point))
        }
      )
    )

  // Whether an atom's rule has a pane for its value.
  let paned = (atom: Doc.atom) =>
    state.live.rules
    ->Dict.get(atom.format)
    ->Option.mapOr(false, rule => rule.paned && rule.parses(atom.value))

  // Shows an atom as its rule decides. A rule with a pane shows it, a rule
  // with neither a pane nor an editor opens the box at the end of its text,
  // and a format with no rule, or a value its rule refuses, opens nothing.
  let show = (id: Doc.id) =>
    switch doc(state).atoms->Dict.get(id) {
    | Some(atom) if enters(atom) =>
      state.selected = None
      apply(doc => Edit.enter(doc, ~id))
    | Some(atom) if paned(atom) => state.selected = Some(id)
    | _ => state.selected = None
    }

  // The atom a whole block holds.
  let atomOf = (block: Doc.block) =>
    switch Runs.refStarting(block.content, 0) {
    | Some({kind: Ref(id)}) => Some(id)
    | _ => None
    }

  // The whole block an atom fills, in a section the person may edit.
  let wholeOf = (id: Doc.id) =>
    editable
      ? doc(state).blocks->Array.find(block =>
          Behavior.whole(block.form) && atomOf(block) == Some(id)
        )
      : None

  // The atom of the whole block the selection holds alone.
  let heldAtom = () =>
    Edit.heldAlone(doc(state))
    ->Option.flatMap(id => Doc.block(doc(state), id))
    ->Option.flatMap(atomOf)

  let focusRoot = () =>
    root.current->Nullable.toOption->Option.forEach(root => focusOn(root, doc(state), ~prefix))

  // A section with no block has no place for a caret: the focus makes an
  // empty paragraph and puts the caret in it.
  let onFocus = _ =>
    if editable && doc(state).blocks->Array.length == 0 {
      let point = {Doc.block: mint(), offset: 0}
      apply(doc => {
        ...doc,
        blocks: [{id: point.block, form: Paragraph, content: {text: "", marks: []}}],
        selection: Some({anchor: point, focus: point, pending: []}),
      })
    }

  // The edge of a block away from the anchor, so a selection that ends
  // there runs through the block.
  let farEdge = (id: Doc.id) => {
    let doc = doc(state)
    let below =
      doc.selection->Option.mapOr(true, ({anchor}) =>
        Edit.indexOf(doc, id) >= Edit.indexOf(doc, anchor.block)
      )
    {Doc.block: id, offset: below ? Edit.blockOf(doc, id).content.text->String.length : 0}
  }

  // The point under the pointer: where the browser would put a caret, or
  // when the browser tells no caret, the start of the cell under it, or
  // else the far edge of the block under it.
  let pointUnder = (event: Browser.event) =>
    root.current
    ->Nullable.toOption
    ->Option.flatMap(root => {
      let caret =
        Browser.caretUnder(root, event)
        ->Nullable.toOption
        ->Option.flatMap(((node, offset)) => pointOf(root, node, offset, ~prefix))
      switch caret {
      | Some(point) => Some(point)
      | None =>
        event
        ->Browser.pointed
        ->Nullable.toOption
        ->Option.flatMap(node =>
          switch Browser.cellAround(node) {
          | Some(cell) => pointOf(root, cell, 0, ~prefix)
          | None => pointOf(root, node, 0, ~prefix)->Option.map(point => farEdge(point.block))
          }
        )
      }
    })

  // A press that the view drags follows the pointer until the button is
  // up. Once the pointer leaves what `holds` keeps, the press is a drag,
  // and the focus of the selection follows the point under the pointer. A
  // press that never leaves is a click.
  let follow = (~holds: Doc.point => bool, ~onClick) => {
    let left = ref(false)
    let rec move = (event: Browser.event) =>
      if Browser.pressed(event) {
        pointUnder(event)->Option.forEach(point => {
          left := left.contents || !holds(point)
          let next = Edit.focus(doc(state), point)
          if left.contents && next.selection != doc(state).selection {
            apply(_ => next)
          }
        })
      } else {
        up(event)
      }
    and up = (_: Browser.event) => {
      Browser.unlisten("mousemove", move)
      Browser.unlisten("mouseup", up)
      if !left.contents {
        onClick()
      }
    }
    Browser.listen("mousemove", move)
    Browser.listen("mouseup", up)
  }

  // Selects a whole block, or with Shift extends the selection through it.
  let hold = (id: Doc.id, ~extend) =>
    if extend {
      apply(doc => Edit.focus(doc, {block: id, offset: 0}))
    } else if Edit.heldAlone(doc(state)) != Some(id) {
      apply(doc => Edit.selectWhole(doc, id))
      focusRoot()
    }

  // A press on a rule selects it, or with Shift extends the selection
  // through it, and may become a drag.
  let holdRule = (id: Doc.id, ~extend) => {
    hold(id, ~extend)
    follow(~holds=point => point.block == id, ~onClick=() => ())
  }

  // A click on an atom in a sentence puts the caret after it and shows it.
  // A first click on an atom that fills a whole block selects the block
  // whole, the next shows the atom, and the one after hides its pane. With
  // Shift, the click extends the selection through the block. A press on
  // such an atom may become a drag, and a drag shows nothing.
  let open_ = (id: Doc.id, ~extend) =>
    switch wholeOf(id) {
    | Some(block) =>
      let shows = !extend && heldAtom() == Some(id) && state.selected != Some(id)
      state.selected = None
      hold(block.id, ~extend)
      follow(~holds=point => point.block == block.id, ~onClick=() => shows ? show(id) : ())
    | None =>
      after(id)
      show(id)
    }

  // A press with Alt in a cell selects that cell, and a drag selects the
  // cells from it to the cell under the pointer.
  let pickCells = (cell: Browser.node) =>
    root.current
    ->Nullable.toOption
    ->Option.flatMap(root => pointOf(root, cell, 0, ~prefix))
    ->Option.forEach(point => {
      state.selected = None
      apply(doc => Edit.selectCells(doc, ~anchor=point, ~focus=point))
      focusRoot()
      follow(~holds=_ => false, ~onClick=() => ())
    })

  // Hides the pane and gives the text back its caret, after the atom.
  let leave = (id: Doc.id) => {
    state.selected = None
    after(id)
    focusRoot()
  }

  // What a rule's editor changes, applied to the atom.
  let changes = (id: Doc.id) =>
    (change: Rule.edit) =>
      apply(doc => {
        let doc = change.value->Option.mapOr(doc, value => Edit.value(doc, ~id, ~value))
        let doc = change.placement->Option.mapOr(doc, placement => Edit.place(doc, ~id, ~placement))
        change.uses
        ->Option.getOr(Dict.make())
        ->Dict.toArray
        ->Array.reduce(doc, (doc, (key, row)) => Edit.use(doc, ~key, ~row))
      })

  // The editor of an atom, drawn where the atom draws, when the person may
  // edit the section.
  let editorOf = (atom: Rule.atom, ~display) =>
    state.live.rules
    ->Dict.get(atom.format)
    ->Option.flatMap(rule =>
      rule.editor(atom, ~display, ~onChange=changes(atom.id), ~onLeave=() => leave(atom.id))
    )

  // Leaves the box by an act and gives the editor back its caret.
  let leaveBy = (act: Doc.t => Doc.t) => {
    apply(act)
    if doc(state).editing == None {
      focusRoot()
    }
  }

  // Reads the focused block back, as the browser left it.
  let readBack = () =>
    root.current
    ->Nullable.toOption
    ->Option.forEach(root =>
      selected(root)->Option.forEach(((anchor, focus)) => {
        let text =
          Browser.selectionIn(root)
          ->Nullable.toOption
          ->Option.flatMap(s => s->Browser.focusNode->Nullable.toOption)
          ->Option.flatMap(blockId)
          ->Option.map(((block, _)) => Browser.plainText(block))
        switch text {
        | Some(text) if anchor.block == focus.block =>
          // The model keeps the caret from before the edit: it bounds the
          // diff, and the marks a typed letter takes hang on it. The DOM's
          // caret is where the edit leaves it.
          apply(
            doc =>
              Shortcut.input(
                doc,
                ~text,
                ~anchor=anchor.offset,
                ~focus=focus.offset,
                ~shortcuts=state.shortcuts,
                ~mint,
                ~mintAtom,
              ),
          )
        | _ => ()
        }
      })
    )

  // The model's selection, brought level with the DOM's. A key can arrive
  // before `selectionchange` has, so every handler starts here.
  let sync = () =>
    root.current
    ->Nullable.toOption
    ->Option.flatMap(selected)
    ->Option.forEach(((anchor, focus)) =>
      if !same(Some((anchor, focus)), doc(state).selection) {
        apply(doc => Edit.select(doc, ~anchor, ~focus))
      }
    )

  // A paste that holds a file the host takes: the atom it answers goes in
  // a display block, and the text the paste also holds goes nowhere, since
  // it is most often the file's name. A pasted atom shows no pane.
  let onPaste = (event: Browser.event) =>
    switch (paste, event->Browser.clipboard->Nullable.toOption) {
    | (Some(paste), Some(transfer)) =>
      switch transfer->Browser.files->Array.findMap(paste) {
      | Some({format, value, uses}) =>
        Browser.prevent(event)
        sync()
        let atom = mintAtom()
        let block = mint()
        apply(~shows=false, doc => Edit.embed(doc, ~atom, ~block, ~format, ~value, ~uses))
      | None => ()
      }
    | _ => ()
    }

  // A copy writes the selection as markdown, and the page as drawn for the
  // apps that read rich text. A cut then removes the range. A caret copies
  // nothing, and the browser does as it would.
  let onCopy = (event: Browser.event, ~cut) => {
    sync()
    switch (Clipboard.copy(doc(state)), event->Browser.clipboard->Nullable.toOption) {
    | (Some(markdown), Some(transfer)) =>
      Browser.prevent(event)
      transfer->Browser.setData("text/plain", markdown)

      // The page draws the text between the corners of selected cells, and
      // not the cells: they go as markdown alone.
      if Edit.selectedCells(doc(state)) == None {
        root.current
        ->Nullable.toOption
        ->Option.forEach(root => transfer->Browser.setData("text/html", Browser.selectedHtml(root)))
      }
      if cut && editable {
        apply(Edit.deleteBackward)
      }
    | _ => ()
    }
  }

  // During a composition the DOM holds the composed text and the model does
  // not, so their offsets disagree: the browser's text is read back at
  // `compositionend`. A composition event cannot be cancelled either.
  let rec onBeforeInput = (event: Browser.event) =>
    if !state.composing && !(event->Browser.composing) {
      beforeInput(event)
    }

  and beforeInput = (event: Browser.event) => {
    sync()
    let doc = doc(state)
    let prevent = () => event->Browser.prevent
    switch (event->Browser.inputType, lone) {
    | ("insertParagraph", Some(host)) =>
      prevent()
      switch Edit.split(doc, ~id=own()).blocks {
      | [first, second] =>
        host.onEnter({
          before: host.write({...doc, blocks: [first]}),
          after: host.write({...doc, blocks: [second]}),
        })
      | _ => ()
      }
    | ("deleteContentBackward", Some(host))
      if switch doc.selection {
      | Some({anchor, focus}) => anchor == focus && focus.offset == 0
      | None => false
      } =>
      prevent()
      host.onBackspaceAtStart()
    | (inputType, _) => inputOf(event, ~inputType, ~doc)
    }
  }

  and inputOf = (event: Browser.event, ~inputType, ~doc) => {
    let prevent = () => event->Browser.prevent
    switch inputType {
    | "insertParagraph" =>
      prevent()
      let id = mint()
      apply(doc => Shortcut.enter(doc, ~id, ~shortcuts=state.shortcuts, ~mintAtom))
    | "insertLineBreak" =>
      prevent()
      apply(doc => Edit.lineBreak(doc, ~id=mint()))
    | "historyUndo" =>
      prevent()
      move(Typed.undo)
    | "historyRedo" =>
      prevent()
      move(Typed.redo)
    | "insertFromDrop" => prevent()
    | "deleteContentBackward"
      if Edit.undoes(doc) ||
      inStart(doc) ||
      across(doc) ||
      Edit.crossesCells(doc) ||
      atCellEdge(doc, ~atStart=true) ||
      caretAt(doc, ~atStart=true) ||
      besideAtom(doc, ~after=true) ||
      overAtom(doc) =>
      prevent()
      apply(Edit.deleteBackward)
    | "deleteContentForward"
      if inStart(doc) ||
      across(doc) ||
      Edit.crossesCells(doc) ||
      atCellEdge(doc, ~atStart=false) ||
      caretAt(doc, ~atStart=false) ||
      besideAtom(doc, ~after=false) ||
      overAtom(doc) =>
      prevent()
      apply(Edit.deleteForward)
    | "formatBold" =>
      prevent()
      apply(doc => Edit.toggle(doc, ~mark="bold"))
    | "formatItalic" =>
      prevent()
      apply(doc => Edit.toggle(doc, ~mark="italic"))
    | "insertFromPaste" =>
      prevent()
      event
      ->Browser.transfer
      ->Nullable.toOption
      ->Option.map(t => t->Browser.getData("text/plain"))
      ->Option.getOr("")
      ->pasteText
    // A longer deletion, such as a word's, stops at the edge of a cell.
    | deletion
      if deletion->String.startsWith("delete") &&
        atCellEdge(doc, ~atStart=deletion->String.endsWith("Backward")) =>
      prevent()
      apply(deletion->String.endsWith("Backward") ? Edit.deleteBackward : Edit.deleteForward)
    | _ if across(doc) || Edit.crossesCells(doc) || Edit.heldAlone(doc) != None =>
      prevent()
      apply(doc => Edit.typeOver(doc, ~data=event->Browser.data->Nullable.toOption))
    | _ => ()
    }
  }

  let onInput = (event: Browser.event) =>
    if !(event->Browser.composing) && !state.composing {
      readBack()
    }

  let onCompositionStart = _ => {
    sync()
    state.composing = true
  }

  // Escape in a pane hides it, and the selection stays.
  // Escape in the pane of a display hides the pane and leaves the display
  // selected, even when the rule's own Escape left first.
  let onPaneKeyDown = (id: Doc.id, event: ReactEvent.Keyboard.t) =>
    switch (event->ReactEvent.Keyboard.key, wholeOf(id)) {
    | ("Escape", Some(block)) =>
      event->ReactEvent.Keyboard.preventDefault
      state.selected = None
      apply(doc => Edit.selectWhole(doc, block.id))
      focusRoot()
    | ("Escape", None) =>
      event->ReactEvent.Keyboard.preventDefault
      state.selected = None
      focusRoot()
    | _ => ()
    }

  let onTextKeyDown = (event: ReactEvent.Keyboard.t) => {
    sync()
    let plain =
      !(event->ReactEvent.Keyboard.shiftKey) &&
      !(event->ReactEvent.Keyboard.altKey) &&
      !(event->ReactEvent.Keyboard.metaKey) &&
      !(event->ReactEvent.Keyboard.ctrlKey)
    let command = event->ReactEvent.Keyboard.metaKey || event->ReactEvent.Keyboard.ctrlKey
    let key = event->ReactEvent.Keyboard.key
    if !command && (key->String.length == 1 || key == "Backspace" || key == "Delete") {
      setTyping(_ => true)
    } else if key->String.startsWith("Arrow") || key == "Home" || key == "End" {
      setTyping(_ => false)
    }
    let atEdgeLine = (~up, ~atFocus=false) =>
      Edit.heldAlone(doc(state)) != None ||
        root.current
        ->Nullable.toOption
        ->Option.flatMap(root => Browser.selectionIn(root)->Nullable.toOption)
        ->Option.mapOr(true, selection => Browser.onEdgeLine(selection, up, atFocus))
    let shifted =
      event->ReactEvent.Keyboard.shiftKey &&
      !(event->ReactEvent.Keyboard.altKey) &&
      !(event->ReactEvent.Keyboard.metaKey) &&
      !(event->ReactEvent.Keyboard.ctrlKey)
    // Shift+Up and Shift+Down in a table are the core's: they select cells.
    // In a cell that wraps, the browser keeps them until the focus reaches
    // the cell's first or last line.
    let byRows = (~up) =>
      shifted &&
      Edit.inOneTable(doc(state)) &&
      (Edit.selectedCells(doc(state)) != None || atEdgeLine(~up, ~atFocus=true))
    // Shift+Left and Shift+Right in a table are the core's: the browser stops
    // the focus at the invisible mark that counts as a cell's newline.
    let byCharacter = shifted && inTable(doc(state)) && Edit.selectedCells(doc(state)) == None
    // Cmd+Shift+Left and Cmd+Shift+Right in a table are the core's: they
    // stop at the cell's edge, then select cells.
    let byCell =
      command &&
      event->ReactEvent.Keyboard.shiftKey &&
      !(event->ReactEvent.Keyboard.altKey) &&
      inTable(doc(state))
    // An arrow is the core's when it moves the selection, and the browser's
    // otherwise. In a table the browser would take the caret out of the
    // rows to no block, so an arrow the core leaves there does nothing.
    let arrow = (edit: Doc.t => Doc.t) => {
      let before = doc(state)
      let after = edit(before)
      if after !== before || inTable(before) {
        event->ReactEvent.Keyboard.preventDefault
      }
      if after !== before {
        apply(_ => after)
      }
    }
    switch event->ReactEvent.Keyboard.key {
    | "Escape" if editable && carded(state) != None =>
      event->ReactEvent.Keyboard.preventDefault
      state.dismissed = carded(state)->Option.map(linkKey)
    | "Enter" if command && (inCode(doc(state)) || inTable(doc(state))) =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.below(doc, ~id=mint()))
    | "Tab"
      if inCallout(doc(state)) ||
      inCode(doc(state)) ||
      inTable(doc(state)) ||
      (unfinishedLine(doc(state)) && !(event->ReactEvent.Keyboard.shiftKey)) =>
      event->ReactEvent.Keyboard.preventDefault
      event->ReactEvent.Keyboard.shiftKey
        ? apply(Edit.shiftTab)
        : apply(doc => Shortcut.tab(doc, ~id=mint()))
    | "ArrowUp" if byRows(~up=true) => arrow(Edit.shiftUp)
    | "ArrowDown" if byRows(~up=false) => arrow(Edit.shiftDown)
    | "ArrowLeft" if byCharacter => arrow(Edit.shiftLeft)
    | "ArrowRight" if byCharacter => arrow(Edit.shiftRight)
    | "ArrowLeft" if byCell => arrow(Edit.cmdShiftLeft)
    | "ArrowRight" if byCell => arrow(Edit.cmdShiftRight)
    | "ArrowUp" if plain && atEdgeLine(~up=true) => arrow(Edit.up)
    | "ArrowDown" if plain && atEdgeLine(~up=false) => arrow(Edit.down)
    | "Backspace"
      if inTable(doc(state)) &&
      event->ReactEvent.Keyboard.ctrlKey &&
      event->ReactEvent.Keyboard.altKey =>
      event->ReactEvent.Keyboard.preventDefault
      apply(event->ReactEvent.Keyboard.shiftKey ? Edit.deleteColumn : Edit.deleteRow)
    | "Escape" if lone->Option.isSome =>
      event->ReactEvent.Keyboard.preventDefault
      lone->Option.forEach(host => host.onLeave())
    | "ArrowRight" if plain && !across(doc(state)) =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.right(doc, ~enters))
    | "ArrowLeft" if plain && !across(doc(state)) =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.left(doc, ~enters))
    | "z" | "Z" if command =>
      event->ReactEvent.Keyboard.preventDefault
      move(event->ReactEvent.Keyboard.shiftKey ? Typed.redo : Typed.undo)
    | "y" if event->ReactEvent.Keyboard.ctrlKey && !Browser.isMac() =>
      event->ReactEvent.Keyboard.preventDefault
      move(Typed.redo)
    | "b" if command =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.toggle(doc, ~mark="bold"))
    | "i" if command =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.toggle(doc, ~mark="italic"))
    | "e" if command =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.toggle(doc, ~mark="code"))
    // Cmd+M inserts a formula at the caret and opens its box.
    | "m" if command =>
      event->ReactEvent.Keyboard.preventDefault
      let id = mintAtom()
      apply(doc =>
        Edit.insert(doc, ~id, ~format="latex", ~value=String(""))->Edit.enter(~id, ~offset=0)
      )
    // The forms go by key code: with Alt held, a digit's key is a symbol.
    | _ if command && event->ReactEvent.Keyboard.altKey =>
      let form = switch event->ReactEvent.Keyboard.code {
      | "Digit0" => Some(Doc.Paragraph)
      | "Digit1" => Some(Heading(1))
      | "Digit2" => Some(Heading(2))
      | "Digit3" => Some(Heading(3))
      | "Digit4" => Some(Display)
      | _ => None
      }
      form->Option.forEach(form => {
        event->ReactEvent.Keyboard.preventDefault
        apply(doc => Edit.form(doc, ~form))
      })
    | _
      if command &&
      event->ReactEvent.Keyboard.shiftKey &&
      event->ReactEvent.Keyboard.code == "Digit8" =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.form(doc, ~form=Item))
    | _
      if command &&
      event->ReactEvent.Keyboard.shiftKey &&
      event->ReactEvent.Keyboard.code == "Digit7" =>
      event->ReactEvent.Keyboard.preventDefault
      apply(doc => Edit.form(doc, ~form=Numbering.first))
    | _ => ()
    }
  }

  // The atom of this editor a node sits in. An editor inside an atom has
  // no atom around it of its own.
  let atomAt = (node: Browser.node) =>
    root.current->Nullable.toOption->Option.flatMap(root => Browser.refAround(node, ~root))

  // A double click on the atom of a whole block held alone shows it.
  let onDoubleClick = (event: ReactEvent.Mouse.t) =>
    switch (event->Browser.mouseTarget->Nullable.toOption->Option.flatMap(atomAt), heldAtom()) {
    | (Some(id), Some(held)) if id == held => show(id)
    | _ => ()
    }

  // A key inside an atom is its rule's.
  // A key pressed during a composition is the composition's: macOS sends
  // the letter after a dead key, or the dead key again, as a keydown.
  let onKeyDown = (event: ReactEvent.Keyboard.t) =>
    switch event->Browser.keyTarget->Nullable.toOption->Option.flatMap(atomAt) {
    | Some(_) => ()
    | None if state.composing => ()
    | None => onTextKeyDown(event)
    }

  // The link of the model a node sits in, read from its `data-link` and its
  // block.
  let linkAt = (node: Browser.node): option<Edit.linked> =>
    root.current
    ->Nullable.toOption
    ->Option.flatMap(root =>
      (Browser.isText(node) ? node->Browser.parent->Nullable.toOption : Some(node))
      ->Option.flatMap(element => element->Browser.closest("a[data-link]")->Nullable.toOption)
      ->Option.filter(link => owns(root, link))
    )
    ->Option.flatMap(link =>
      switch (
        link->Browser.attribute("data-link")->Nullable.toOption->Option.flatMap(Int.fromString(_)),
        blockId(link),
      ) {
      | (Some(start), Some((_, id))) =>
        Doc.block(doc(state), id)->Option.flatMap(block =>
          block.content.marks->Array.findMap(
            mark =>
              switch mark.kind {
              | Link(href) if mark.start == start =>
                Some({Edit.block: id, start, stop: mark.stop, href})
              | _ => None
              },
          )
        )
      | _ => None
      }
    )
  // A press on a link that ends as a click shows its card. The browser
  // places the caret, but it can put it just outside the link at its edge,
  // and jsdom gives no caret from a point: a caret that is not in the link
  // goes to its end.
  let pressLink = (link: Edit.linked) =>
    follow(
      ~holds=point =>
        point.block == link.block && point.offset >= link.start && point.offset <= link.stop,
      ~onClick=() => {
        state.dismissed = None
        if Edit.linkAt(doc(state))->Option.map(linkKey) != Some(linkKey(link)) {
          let point = {Doc.block: link.block, offset: link.stop}
          apply(doc => Edit.placeAt(doc, point)->Edit.link(~href=link.href))
        }
      },
    )
  // A mouse down in the text hides the pane, and the browser places the
  // caret. A mouse down in an atom drawn as its editor selects it, and an
  // atom drawn otherwise selects itself.
  let onTextMouseDown = target =>
    switch target->Option.flatMap(atomAt) {
    | None => state.selected = None
    | Some(id) =>
      switch doc(state).atoms->Dict.get(id) {
      | Some(atom)
        if editable &&
        state.live.rules
        ->Dict.get(atom.format)
        ->Option.mapOr(false, rule => rule.editable && rule.parses(atom.value)) =>
        state.selected = paned(atom) ? Some(id) : None
      | _ => ()
      }
    }
  let cellAt = (node: Browser.node) =>
    Browser.cellAround(node)->Option.filter(cell =>
      root.current->Nullable.toOption->Option.mapOr(false, root => owns(root, cell))
    )
  // Chrome puts a click beside a row of a table after the table, on no
  // block. The caret goes to the end of the row level with the click, and
  // the DOM caret into it, so a letter or Enter lands in the row.
  let onMouseUp = (event: ReactEvent.Mouse.t) =>
    root.current
    ->Nullable.toOption
    ->Option.forEach(root =>
      switch Browser.selectionIn(root)->Nullable.toOption {
      | Some(selection)
        if Browser.collapsed(selection) &&
        selection
        ->Browser.focusNode
        ->Nullable.toOption
        ->Option.flatMap(node => pointOf(root, node, selection->Browser.focusOffset, ~prefix))
        ->Option.isNone =>
        Browser.rowLevel(root, event)
        ->Nullable.toOption
        ->Option.filter(row => owns(root, row))
        ->Option.flatMap(blockId)
        ->Option.map(endIn)
        ->Option.orElse(selected(root)->Option.map(((_, focus)) => focus))
        ->Option.forEach(point => {
          apply(doc => Edit.select(doc, ~anchor=point, ~focus=point))
          doc(state).selection->Option.forEach(model => place(root, model, selection))
        })
      | _ => ()
      }
    )

  let onMouseDown = (event: ReactEvent.Mouse.t) => {
    let target = event->Browser.mouseTarget->Nullable.toOption
    switch (target->Option.flatMap(linkAt), target->Option.flatMap(cellAt)) {
    | (_, Some(cell)) if editable && event->ReactEvent.Mouse.altKey =>
      event->ReactEvent.Mouse.preventDefault
      pickCells(cell)
    | (Some(link), _) if editable =>
      onTextMouseDown(target)
      pressLink(link)
    | _ => onTextMouseDown(target)
    }
  }

  // An event inside an atom is its rule's.
  let outsideAtoms = (handler, event) =>
    switch event->Browser.target->Nullable.toOption->Option.flatMap(atomAt) {
    | Some(_) => ()
    | None => handler(event)
    }

  // The frame of a callout, and the id of its start, around a node of this
  // editor.
  let calloutAround = (root: Browser.node, node: Browser.node) =>
    (Browser.isText(node) ? node->Browser.parent->Nullable.toOption : Some(node))
    ->Option.flatMap(element => element->Browser.closest(".callout")->Nullable.toOption)
    ->Option.filter(callout => owns(root, callout))
    ->Option.flatMap(callout =>
      callout
      ->Browser.query(`[id^='block-${prefix}']`)
      ->Nullable.toOption
      ->Option.flatMap(blockId)
      ->Option.map(((_, id)) => (callout, id))
    )

  // The block of this editor a node sits in. The head of a callout is its
  // start's.
  let blockAround = (node: Browser.node) =>
    root.current
    ->Nullable.toOption
    ->Option.flatMap(root =>
      switch blockId(node) {
      | Some((element, id)) if owns(root, element) => Some(id)
      | _ => calloutAround(root, node)->Option.map(((_, id)) => id)
      }
    )

  // The element a block's grip and line measure: a callout's frame for its
  // start, and the block's own element otherwise.
  let measured = (id: Doc.id) =>
    root.current
    ->Nullable.toOption
    ->Option.flatMap(root =>
      blockElement(root, id, ~prefix)->Option.map(element =>
        Doc.block(doc(state), id)->Option.mapOr(false, Doc.isStart)
          ? calloutAround(root, element)->Option.mapOr(element, ((callout, _)) => callout)
          : element
      )
    )

  // The grip goes to the block the caret goes to, on every move of the
  // caret. A caret in another block shows the grip that typing hid.
  let caret =
    doc(state).selection->Option.map(({focus}) => focus.block ++ ":" ++ Int.toString(focus.offset))
  let caretBlock = React.useRef(None)
  React.useEffect1(() => {
    doc(state).selection->Option.forEach(({focus: {block}}) => {
      if target != Some(block) {
        setTarget(_ => Some(block))
      }
      if caretBlock.current != Some(block) {
        caretBlock.current = Some(block)
        setTyping(_ => false)
      }
      let cell =
        Edit.inTable(doc(state))->Option.map(
          ((index, at)) => (Edit.blockAt(doc(state), index).id, at),
        )
      if column != cell {
        setColumn(_ => cell)
      }
    })
    None
  }, [caret])

  // The block whose grip shows: the one a drag carries, or else the target,
  // unless typing hid it. A header has no grip.
  let gripped = if !editable {
    None
  } else {
    switch carried {
    | Some(id) => Some(id)
    | None => typing ? None : target
    }->Option.filter(id =>
      Doc.block(doc(state), id)->Option.mapOr(false, block => !Doc.isHeader(block))
    )
  }

  // The block level with a height on the page, and its box: the one whose
  // box holds the height, the smallest when boxes nest, or else the
  // nearest. A callout's frame stands for its start.
  let levelWith = (y: float) => {
    let distance = (box: Browser.box) =>
      y < box.top ? box.top -. y : y > box.bottom ? y -. box.bottom : 0.
    doc(state).blocks
    ->Array.filterMap(block =>
      measured(block.id)->Option.map(element => (block.id, element->Browser.box))
    )
    ->Array.reduce(None, (best, (id, box)) =>
      switch best {
      | Some((_, chosen)) if distance(chosen) < distance(box) => best
      | Some((_, chosen))
        if distance(chosen) == distance(box) && chosen.height <= box.height => best
      | _ => Some((id, box))
      }
    )
  }

  // Whether a node is the margin beside the text, the grip, or a gap of
  // the text between blocks: places in no block, where the mouse stands
  // level with one.
  let beside = (node: Browser.node) =>
    [gutter.current, grip.current, root.current]->Array.some(place =>
      place->Nullable.toOption->Option.mapOr(false, place => place->Browser.contains(node))
    )

  // A move of the mouse at the place of the last is the browser's, after
  // the text under it moved. Over a block the grip goes to that block, and
  // beside one to the block level with the mouse.
  let onFrameMouseMove = (event: ReactEvent.Mouse.t) => {
    let at = (event->ReactEvent.Mouse.clientX, event->ReactEvent.Mouse.clientY)
    if lastMove.current != Some(at) {
      lastMove.current = Some(at)
      setTyping(_ => false)
      let node = event->Browser.mouseTarget->Nullable.toOption
      let y = Int.toFloat(event->ReactEvent.Mouse.clientY)
      switch node->Option.flatMap(blockAround) {
      | Some(id) => Some(id)
      | None if node->Option.mapOr(false, beside) => levelWith(y)->Option.map(Pair.first)
      | None => None
      }->Option.forEach(id => {
        setTarget(_ => Some(id))
        let cell = switch node->Option.flatMap(cellAt) {
        | Some(cell) => Some(Some((id, Browser.cellIndex(cell))))
        | None if Doc.block(doc(state), id)->Option.mapOr(false, Doc.isTable) => None
        | None => Some(None)
        }
        cell->Option.forEach(cell =>
          if column != cell {
            setColumn(_ => cell)
          }
        )
      })
    }
  }

  let onFrameMouseLeave = _ => lastMove.current = None

  // Where a block lands level with the pointer, wherever it is across the
  // page, since a person drags the grip up or down the margin. It lands
  // above the block level with the pointer when the pointer is on its top
  // half, and below it otherwise.
  let placeUnder = (event: Browser.event) => {
    let y = event->Browser.clientY
    levelWith(y)->Option.map(((id, box)) =>
      y < box.top +. box.height /. 2. ? Edit.Above(id) : Below(id)
    )
  }

  // A drag of a grip follows the pointer on the document, so a mouse, a pen
  // and a finger take one path. A ghost of the carried blocks follows the
  // pointer, and the blocks stay in their place. A line shows only where a
  // drop changes the document. Escape ends the drag and drops nothing.
  let carry = (id: Doc.id, event: Browser.event) => {
    let (from, to) =
      Doc.find(doc(state), id)->Option.mapOr((-1, -1), index => Edit.carried(doc(state), index))
    let ids = doc(state).blocks->Array.slice(~start=from, ~end=to + 1)->Array.map(block => block.id)
    let (x, y) = (event->Browser.clientX, event->Browser.clientY)
    let (grabX, grabY, width) =
      ids
      ->Array.get(0)
      ->Option.flatMap(measured)
      ->Option.mapOr((0., 0., 0.), element => {
        let box = element->Browser.box
        (x -. box.left, y -. box.top, box.width)
      })
    let place = ref(None)
    // A press and release that reaches no place and barely moves is a
    // click, which opens a row's menu.
    let dragged = ref(false)
    let moved = (event: Browser.event) =>
      if Math.abs(event->Browser.clientX -. x) > 4. || Math.abs(event->Browser.clientY -. y) > 4. {
        if !dragged.contents {
          setMenu(_ => None)
        }
        dragged := true
      }
    let rec over = (event: Browser.event) => {
      moved(event)
      let next =
        placeUnder(event)->Option.filter(place => Edit.drop(doc(state), ~id, ~place) !== doc(state))
      if next != None {
        dragged := true
      }
      place := next
      setLanding(_ => next)
      let (x, y) = (event->Browser.clientX, event->Browser.clientY)
      setCarrying(carrying => carrying->Option.map(carrying => {...carrying, x, y}))
    }
    and up = (event: Browser.event) => {
      moved(event)
      finish()
      switch place.contents {
      | Some(place) => apply(doc => Edit.drop(doc, ~id, ~place))
      | None if !dragged.contents && Doc.block(doc(state), id)->Option.mapOr(false, Doc.isRow) =>
        setMenu(was => was == Some(Rows(id)) ? None : Some(Rows(id)))
      | None => ()
      }
    }
    and cancel = (_: Browser.event) => finish()
    and escape = (event: Browser.event) =>
      if event->Browser.key == "Escape" {
        Browser.prevent(event)
        finish()
      }
    and finish = () => {
      Browser.unlisten("pointermove", over)
      Browser.unlisten("pointerup", up)
      Browser.unlisten("pointercancel", cancel)
      Browser.unlisten("keydown", escape)
      setLanding(_ => None)
      setCarrying(_ => None)
      Browser.pageCursor("")
    }
    ending.current = finish
    Browser.listen("pointermove", over)
    Browser.listen("pointerup", up)
    Browser.listen("pointercancel", cancel)
    Browser.listen("keydown", escape)
    Browser.pageCursor("grabbing")
    setCarrying(_ => Some({id, ids, x, y, grabX, grabY, width}))
  }

  React.useEffect0(() => Some(() => ending.current()))

  let onGripDown = (event: ReactEvent.Pointer.t) => {
    ReactEvent.Pointer.preventDefault(event)
    gripped->Option.forEach(id => carry(id, event->Obj.magic))
  }

  // The column whose grip shows: the one of the cell the mouse last moved
  // over or the caret last went to, unless typing hid it or a drag runs.
  let columned = if !editable || typing || carrying != None {
    None
  } else {
    column->Option.filter(((row, at)) =>
      Doc.block(doc(state), row)->Option.mapOr(false, block =>
        Doc.isTable(block) && at < Table.count(block.content.text)
      )
    )
  }

  // The cell a choice of a menu acts on. A row's menu takes the caret's
  // cell when the caret is in that row, and else the row's first cell. A
  // column's menu takes the caret's row when the caret is in its table, and
  // else the row the mouse was over.
  let cellFor = (doc: Doc.t, menu) => {
    let caret =
      Edit.inTable(doc)->Option.map(((index, at)) => (index, Edit.blockAt(doc, index).id, at))
    switch menu {
    | Rows(row) =>
      switch caret {
      | Some((_, id, _)) if id == row => doc
      | _ => Edit.cellEnd(doc, row, 0)
      }
    | Columns(row, at) =>
      switch (caret, Doc.find(doc, row)) {
      | (Some((index, id, _)), Some(mine))
        if Edit.headerOf(doc, index) == Edit.headerOf(doc, mine) =>
        Edit.cellEnd(doc, id, at)
      | _ => Edit.cellEnd(doc, row, at)
      }
    }
  }

  let choose = (menu, edit) => {
    setMenu(_ => None)
    apply(doc => edit(cellFor(doc, menu)))
  }

  let onColumnGripUp = _ =>
    columned->Option.forEach(((row, at)) =>
      setMenu(was => was == Some(Columns(row, at)) ? None : Some(Columns(row, at)))
    )

  // An open menu closes on Escape, and on a press outside it and outside
  // the grip that opened it.
  React.useEffect1(() => {
    let listening = opened => {
      let close = () => setMenu(current => current == Some(opened) ? None : current)
      let escape = (event: Browser.event) =>
        if event->Browser.key == "Escape" {
          Browser.prevent(event)
          close()
        }
      let opener = switch opened {
      | Rows(_) => grip
      | Columns(_) => columnGrip
      }
      let holds = (node: Browser.node, element: React.ref<Nullable.t<Dom.element>>) =>
        element.current
        ->Nullable.toOption
        ->Option.mapOr(false, element => element->Browser.contains(node))
      let inside = node => holds(node, menuElement) || holds(node, opener)
      let press = (event: Browser.event) =>
        if !(event->Browser.pointed->Nullable.toOption->Option.mapOr(false, inside)) {
          close()
        }
      Browser.listen("keydown", escape)
      Browser.listen("pointerdown", press)
      () => {
        Browser.unlisten("keydown", escape)
        Browser.unlisten("pointerdown", press)
      }
    }
    menu->Option.map(listening)
  }, [menu])

  // The header cell of a column, in the table of a row.
  let headerCell = (row, at) =>
    Doc.find(doc(state), row)
    ->Option.flatMap(index =>
      measured(Edit.blockAt(doc(state), Edit.headerOf(doc(state), index)).id)
    )
    ->Option.flatMap(header => Browser.cellsOf(header)->Array.get(at))

  // The menu that shows: one whose row is still in the document, and whose
  // column is still in its row, while no drag runs.
  let shownMenu = if !editable || carrying != None {
    None
  } else {
    menu->Option.filter(menu =>
      switch menu {
      | Rows(row) => Doc.block(doc(state), row)->Option.mapOr(false, Doc.isRow)
      | Columns(row, at) =>
        Doc.block(doc(state), row)->Option.mapOr(false, block =>
          Doc.isTable(block) && at < Table.count(block.content.text)
        )
      }
    )
  }

  // The grip and the line sit level with the block they stand by.
  React.useLayoutEffectOnEveryRender(() => {
    let level = (node: Nullable.t<Dom.element>, id, ~bottom) =>
      switch (node->Nullable.toOption, frame.current->Nullable.toOption) {
      | (Some(node), Some(frame)) =>
        measured(id)->Option.forEach(element => {
          let box = element->Browser.box
          node->Browser.placeTop((bottom ? box.bottom : box.top) -. (frame->Browser.box).top)
        })
      | _ => ()
      }
    faint.current->Array.forEach(node => node->Browser.removeAttribute("data-carried"))
    faint.current = []
    switch carrying {
    | Some({ids, x, y, grabX, grabY, width}) =>
      faint.current = ids->Array.filterMap(measured)
      faint.current->Array.forEach(node => node->Browser.setAttribute("data-carried", ""))
      ghost.current
      ->Nullable.toOption
      ->Option.forEach(node => {
        if node->Browser.children->Browser.listed->Array.length == 0 {
          node->Browser.copyInto(faint.current)
        }
        node->Browser.placeAt(x -. grabX, y -. grabY, width)
      })
    | None => gripped->Option.forEach(id => level(grip.current, id, ~bottom=false))
    }
    switch landing {
    | Some(Edit.Above(id)) => level(line.current, id, ~bottom=false)
    | Some(Below(id)) => level(line.current, id, ~bottom=true)
    | None => ()
    }
    // A table may sit away from the editor's left edge. A row's grip sits
    // at the table's left, and a line between rows spans the table alone.
    let isRow = id => Doc.block(doc(state), id)->Option.mapOr(false, Doc.isRow)
    let alongRow = (node: Nullable.t<Dom.element>, id, ~at) =>
      switch (node->Nullable.toOption, frame.current->Nullable.toOption) {
      | (Some(node), Some(frame)) =>
        switch measured(id) {
        | Some(element) if isRow(id) =>
          let (box, frame) = (element->Browser.box, frame->Browser.box)
          at(node, box, frame)
        | _ => node->Browser.clearSide
        }
      | _ => ()
      }
    if carrying == None {
      gripped->Option.forEach(id =>
        alongRow(grip.current, id, ~at=(node, box, frame) =>
          node->Browser.placeLeft(box.left -. frame.left -. node->Browser.width)
        )
      )
    }
    switch landing {
    | Some(Edit.Above(id)) | Some(Below(id)) =>
      alongRow(line.current, id, ~at=(node, box, frame) =>
        node->Browser.placeSpan(box.left -. frame.left, box.width)
      )
    | None => ()
    }
    // A column's grip and menu sit at the top of its header cell.
    let atHeader = (node: Nullable.t<Dom.element>, row, at, ~wide) =>
      switch (node->Nullable.toOption, frame.current->Nullable.toOption) {
      | (Some(node), Some(frame)) =>
        headerCell(row, at)->Option.forEach(cell => {
          let (box, frame) = (cell->Browser.box, frame->Browser.box)
          if wide {
            node->Browser.placeAt(box.left -. frame.left, box.top -. frame.top, box.width)
          } else {
            node->Browser.placeLeft(box.left -. frame.left)
            node->Browser.placeTop(box.top -. frame.top)
          }
        })
      | _ => ()
      }
    columned->Option.forEach(((row, at)) => atHeader(columnGrip.current, row, at, ~wide=true))
    switch shownMenu {
    | Some(Rows(id)) =>
      // A row's menu drops from its grip.
      switch (
        menuElement.current->Nullable.toOption,
        grip.current->Nullable.toOption,
        frame.current->Nullable.toOption,
      ) {
      | (Some(node), Some(handle), Some(frame)) if gripped == Some(id) =>
        let (box, frame) = (handle->Browser.box, frame->Browser.box)
        node->Browser.placeLeft(box.left -. frame.left)
        node->Browser.placeTop(box.bottom -. frame.top)
      | _ =>
        level(menuElement.current, id, ~bottom=false)
        alongRow(menuElement.current, id, ~at=(node, box, frame) =>
          node->Browser.placeLeft(box.left -. frame.left)
        )
      }
    | Some(Columns(row, at)) => atHeader(menuElement.current, row, at, ~wide=false)
    | None => ()
    }
    None
  })

  let onSelection = _ =>
    switch root.current->Nullable.toOption {
    | Some(root) if !state.composing =>
      let now = selected(root)
      switch now {
      | Some((anchor, focus))
        if !same(now, doc(state).selection) &&
        shows(root, doc(state), [anchor, focus], ~prefix) =>
        apply(doc => Edit.select(doc, ~anchor, ~focus))
      | _ => ()
      }
    | _ => ()
    }

  // The native listeners: `beforeinput` has no faithful React event. They
  // are attached once, and call the handlers of the latest render, since a
  // host changes the props of a mounted editor.
  let native = {
    beforeInput: event => outsideAtoms(onBeforeInput, event),
    input: event => outsideAtoms(onInput, event),
    paste: event => outsideAtoms(onPaste, event),
    copy: event => outsideAtoms(onCopy(_, ~cut=false), event),
    cut: event => outsideAtoms(onCopy(_, ~cut=true), event),
    selection: onSelection,
  }
  let latest = React.useRef(native)
  React.useLayoutEffectOnEveryRender(() => {
    latest.current = native
    None
  })
  React.useEffect0(() => {
    switch root.current->Nullable.toOption {
    | None => None
    | Some(node) =>
      let listeners = [
        ("beforeinput", event => latest.current.beforeInput(event)),
        ("input", event => latest.current.input(event)),
        ("paste", event => latest.current.paste(event)),
        ("copy", event => latest.current.copy(event)),
        ("cut", event => latest.current.cut(event)),
      ]
      let onSelection = event => latest.current.selection(event)
      listeners->Array.forEach(((name, listener)) => node->Browser.on(name, listener))
      Browser.listen("selectionchange", onSelection)
      Some(
        () => {
          listeners->Array.forEach(((name, listener)) => node->Browser.off(name, listener))
          Browser.unlisten("selectionchange", onSelection)
        },
      )
    }
  })

  // After every render the DOM selection follows the model, while the
  // editor holds the focus.
  let focusing = state.focusing
  React.useLayoutEffectOnEveryRender(() => {
    if focusing {
      state.focusing = false
      focusRoot()
    }
    let current = root.current->Nullable.toOption
    switch (
      current,
      doc(state).selection,
      current->Option.flatMap(root => Browser.selectionIn(root)->Nullable.toOption),
    ) {
    | (Some(root), Some(model), Some(selection))
      if Browser.activeIn(root)
      ->Nullable.toOption
      ->Option.map(active => active === root)
      ->Option.getOr(false) =>
      if !same(selected(root), Some(model)) || loose(root, ~prefix) {
        place(root, model, selection)
      }
    | _ => ()
    }
    None
  })

  let anchorOf = (id: Doc.id) =>
    () =>
      root.current
      ->Nullable.toOption
      ->Option.flatMap(root => root->Browser.query(`[data-ref="${id}"]`)->Nullable.toOption)

  let box = switch doc(state).editing {
  | Some({atom: id, offset}) =>
    switch doc(state).atoms->Dict.get(id)->Option.flatMap(Doc.textOf) {
    | Some(text) =>
      <Floater key=id anchor={anchorOf(id)} className="box">
        <Box
          text
          offset
          readonly={!editable}
          onChange={(text, offset) =>
            if editable {
              apply(doc => Edit.edit(doc, ~id, ~text, ~offset))
            }}
          onKey={key =>
            switch key {
            | "ArrowRight" =>
              leaveBy(doc => Edit.right(doc, ~enters))
              true
            | "ArrowLeft" =>
              leaveBy(doc => Edit.left(doc, ~enters))
              true
            | "Escape" =>
              leaveBy(doc => Edit.leave(doc))
              true
            | _ => false
            }}
          onBlur={() =>
            // The focus went elsewhere: the box closes and the caret stays.
            if doc(state).editing != None {
              apply(doc => {...doc, editing: None})
            }}
        />
      </Floater>
    | None => React.null
    }
  | None => React.null
  }

  // The pane of the selected atom: in the host's slot when it gives one,
  // under the atom otherwise.
  let pane = switch state.selected {
  | Some(id) =>
    switch state.live.atoms->Dict.get(id) {
    | Some(atom) =>
      switch state.live.rules
      ->Dict.get(atom.format)
      ->Option.flatMap(rule =>
        rule.pane(atom, ~onChange=editable ? Some(changes(id)) : None, ~onLeave=() => leave(id))
      ) {
      | Some(drawn) =>
        switch paneAt {
        | Some(slot) =>
          ReactDOM.createPortal(
            <div className="pane" onKeyDown={onPaneKeyDown(id, ...)}> {drawn} </div>,
            slot,
          )
        | None =>
          <Floater key=id anchor={anchorOf(id)} className="pane" onKeyDown={onPaneKeyDown(id, ...)}>
            {drawn}
          </Floater>
        }
      | None => React.null
      }
    | None => React.null
    }
  | None => React.null
  }

  // The card of the link that holds the caret: in the host's slot when it
  // gives one, under the link otherwise. A reader's view has no card.
  let card = switch (editable, carded(state)) {
  | (true, Some(link)) =>
    let edit = change => {
      apply(change)
      focusRoot()
    }
    let drawn =
      <LinkCard
        key={link.block ++ ":" ++ Int.toString(link.start)}
        href=link.href
        onOpen={() =>
          switch onFollow {
          | Some(onFollow) => onFollow(link.href)
          | None => Browser.follow(link.href)
          }}
        onWrite={href =>
          edit(doc =>
            href == ""
              ? Edit.unlink(doc, ~block=link.block, ~start=link.start, ~stop=link.stop)
              : Edit.relink(doc, ~block=link.block, ~start=link.start, ~stop=link.stop, ~href)
          )}
        onRemove={() =>
          edit(doc => Edit.unlink(doc, ~block=link.block, ~start=link.start, ~stop=link.stop))}
        onBack=focusRoot
      />
    let anchor = () =>
      root.current
      ->Nullable.toOption
      ->Option.flatMap(root =>
        root
        ->Browser.queryAll(`a[data-link="${Int.toString(link.start)}"]`)
        ->Browser.listed
        ->Array.find(found => blockId(found)->Option.map(((_, id)) => id) == Some(link.block))
      )
    switch paneAt {
    | Some(slot) => ReactDOM.createPortal(<div className="link-card"> {drawn} </div>, slot)
    | None => <Floater key="link-card" anchor className="link-card"> {drawn} </Floater>
    }
  | _ => React.null
  }

  // An atom of a version, opened from its versions: its rule's pane with no
  // change, or the box read-only.
  let closeVersion = () => state.version = None
  let version = switch state.version {
  | Some({which, id}) =>
    switch versionOf(state, which) {
    | Some(live) =>
      let anchor = () =>
        root.current
        ->Nullable.toOption
        ->Option.flatMap(root =>
          root
          ->Browser.query(`[data-version="${Conflict.key(which)}"][data-version-ref="${id}"]`)
          ->Nullable.toOption
        )
      let atom = live.atoms->Dict.get(id)
      let rule = atom->Option.flatMap(atom => live.rules->Dict.get(atom.format))
      let drawn = switch (atom, rule) {
      | (Some(atom), Some(rule)) => rule.pane(atom, ~onChange=None, ~onLeave=closeVersion)
      | _ => None
      }
      switch (drawn, rule, live.typed.doc.atoms->Dict.get(id)->Option.flatMap(Doc.textOf)) {
      | (Some(drawn), _, _) =>
        <Floater key={"version-" ++ id} anchor className="pane"> {drawn} </Floater>
      | (None, Some({editable: false, paned: false}), Some(text)) =>
        <Floater key={"version-" ++ id} anchor className="box">
          <Box
            text
            offset=0
            readonly=true
            onChange={(_, _) => ()}
            onKey={key =>
              key == "Escape"
                ? {
                    closeVersion()
                    true
                  }
                : false}
            onBlur=closeVersion
          />
        </Floater>
      | _ => React.null
      }
    | None => React.null
    }
  | None => React.null
  }

  let count = state.conflicts->Array.length
  let shown = state.conflicts->Array.get(state.at)
  let bar = switch (count, state.showing) {
  | (0, _) => React.null
  | (_, false) =>
    <button type_="button" className="conflict-pill" onClick={_ => state.showing = true}>
      {React.string("Conflict")}
    </button>
  | (_, true) =>
    <div className="conflicts">
      <button
        type_="button"
        className="conflicts__prev"
        disabled={state.at == 0}
        onClick={_ => {
          state.at = Math.Int.max(state.at - 1, 0)
          state.version = None
        }}
      >
        {React.string("prev")}
      </button>
      <span className="conflicts__at">
        {React.string(`${Int.toString(state.at + 1)} of ${Int.toString(count)}`)}
      </span>
      <button
        type_="button"
        className="conflicts__next"
        disabled={state.at == count - 1}
        onClick={_ => {
          state.at = Math.Int.min(state.at + 1, count - 1)
          state.version = None
        }}
      >
        {React.string("next")}
      </button>
      <button
        type_="button"
        className="conflicts__done"
        onClick={_ => {
          state.showing = false
          state.version = None
          onDone()
        }}
      >
        {React.string("Done")}
      </button>
    </div>
  }

  // While the conflict shows, the layout places every block of the three
  // versions, and the panels of the entries that differ.
  let placed = switch (state.showing, shown) {
  | (true, Some(shown)) =>
    Conflict.layout(shown.conflict, ~current=Storage.write(doc(state), ~id=""))
  | _ => []
  }
  let onMerge = entry =>
    shown->Option.forEach(shown => apply(doc => Conflict.merged(doc, shown.conflict, entry)))
  let onVersion = (which, id) => state.version = Some({which, id})
  let panels = (place: Conflict.placed, ~list) =>
    switch shown {
    | Some(shown) =>
      place.entries
      ->Array.filter(Conflict.shows)
      ->Array.map(entry =>
        <Versions
          key={`versions-${Conflict.kindOf(entry)}-${Conflict.idOf(entry)}`}
          entry
          shown
          list
          offered={Conflict.offered(merge, entry)}
          onMerge
          onOpen=onVersion
        />
      )
      ->React.array
    | None => React.null
    }
  let placeOf = id => placed->Array.find(place => place.block == id)
  // The blocks the section lacks, each after the block of the section
  // before it in the layout, or before every block.
  let following = (id: option<Doc.id>) => {
    let start = switch id {
    | Some(id) => placed->Array.findIndex(place => place.block == id) + 1
    | None => 0
    }
    let rest = placed->Array.slice(~start, ~end=placed->Array.length)
    let stop = rest->Array.findIndex(place => place.current)
    rest->Array.slice(~start=0, ~end=stop == -1 ? rest->Array.length : stop)
  }
  let lacking = (id, ~list) =>
    following(id)
    ->Array.map(place =>
      <React.Fragment key={"lacking-" ++ place.block}>
        {panels(place, ~list)}
        {removedAt(place.block, ~list)}
      </React.Fragment>
    )
    ->React.array

  // The root says which editor a node belongs to.
  React.useLayoutEffect0(() => {
    root.current
    ->Nullable.toOption
    ->Option.forEach(root => root->Browser.setAttribute("data-editor", ""))
    None
  })

  // `pre-wrap` keeps every space as typed: without it Chrome drops a space it
  // deems collapsed while editing, and the model's diff sees a replacement
  // where a letter was inserted.
  // A block editor draws no look of its own, and its root is the element
  // its host names. Its one block is a span inside the root, which a
  // rebuild replaces whole: the browser may already have removed an
  // emptied mark, and React must not remove it again.
  // The box comes after the editor: React attaches refs in tree order, and
  // the box finds its atom by one.
  let held = Edit.held(doc(state))
  // The first and last selected column of a row the selected cells cross.
  let chosen = Edit.selectedCells(doc(state))
  let cellsOf = (block: Doc.block) =>
    chosen->Option.flatMap(({top, bottom, left, right}) => {
      let index = Edit.indexOf(doc(state), block.id)
      index >= top && index <= bottom ? Some((left, right)) : None
    })
  let around = highlight->Option.mapOr(Dict.make(), _ => codeAround(doc(state).blocks))
  // The caret in a block. A range is no caret, so a drag over a veil leaves
  // it folded. A page the person may only read has no caret, so it draws
  // every veil folded.
  let caretsOf = (block: Doc.block) =>
    switch doc(state).selection {
    | Some({anchor, focus}) if editable && anchor == focus && focus.block == block.id => [
        focus.offset,
      ]
    | _ => []
    }
  let marks = state.blocks.marks->Option.getOr([])
  let intoCard = (event: ReactEvent.Focus.t) =>
    relatedTarget(event)
    ->Nullable.toOption
    ->Option.flatMap(node => node->Browser.closest(".link-card")->Nullable.toOption)
    ->Option.isSome
  switch (lone, doc(state).blocks) {
  | (Some(host), [block]) =>
    <>
      {ReactDOM.createElement(
        host.tag,
        ~props={
          style: {whiteSpace: "pre-wrap"},
          ref: ReactDOM.Ref.domRef(root),
          contentEditable: editable,
          suppressContentEditableWarning: true,
          onKeyDown,
          onMouseDown,
          onBlur: event =>
            if !intoCard(event) {
              host.onLeave()
            },
          onCompositionStart,
          onCompositionEnd: _ => {
            state.composing = false
            readBack()
          },
        },
        [
          <Block
            key={block.id ++
            ":" ++
            Int.toString(state.revisions->Dict.get(block.id)->Option.getOr(0))}
            block
            live=state.live
            onOpen=open_
            prefix
            bare=true
            editable
            carets={caretsOf(block)}
            marks
          />,
        ],
      )}
      {card}
    </>
  | _ =>
    <>
      {bar}
      <div
        className="editor__frame"
        style={{position: "relative"}}
        ref={ReactDOM.Ref.domRef(frame)}
        onMouseMove=onFrameMouseMove
        onMouseLeave=onFrameMouseLeave
      >
        <div
          className="editor"
          style={{whiteSpace: "pre-wrap"}}
          ref={ReactDOM.Ref.domRef(root)}
          contentEditable=editable
          suppressContentEditableWarning=true
          onKeyDown
          onMouseDown
          onMouseUp
          onDoubleClick
          onFocus
          onCompositionStart
          onCompositionEnd={_ => {
            state.composing = false
            readBack()
          }}
        >
          {lacking(None, ~list=false)}
          {segments(doc(state).blocks)
          ->Array.map(segment => {
            let (start, blocks) = switch segment {
            | Plain(blocks) => (None, blocks)
            | Framed(start, inside) => (Some(start), [start]->Array.concat(inside))
            }
            let drawn =
              grouped(blocks)
              ->Array.map(group => {
                let head = group->Array.getUnsafe(0)
                let list = Doc.isListed(head.form)
                let aligns = switch head.form {
                | Table({aligns}) => aligns
                | _ => []
                }
                let drawn =
                  group
                  ->Array.map(
                    block =>
                      <React.Fragment key={block.id}>
                        {placeOf(block.id)->Option.mapOr(React.null, place => panels(place, ~list))}
                        <Block
                          key={block.id ++
                          ":" ++
                          Int.toString(state.revisions->Dict.get(block.id)->Option.getOr(0))}
                          block
                          live=state.live
                          onOpen=open_
                          held={held->Array.includes(block.id)}
                          editorOf=?{editable ? Some(editorOf) : None}
                          prefix
                          aligns
                          cells=?{cellsOf(block)}
                          onTick=?{editable ? Some(id => apply(doc => Edit.tick(doc, ~id))) : None}
                          onHold=?{editable ? Some(holdRule) : None}
                          editable
                          ?highlight
                          around=?{around->Dict.get(block.id)}
                          carets={caretsOf(block)}
                          marks
                        />
                        {lacking(Some(block.id), ~list)}
                      </React.Fragment>,
                  )
                  ->React.array
                switch head.form {
                | Numbered({number}) => <ol key={"list-" ++ head.id} start=number> {drawn} </ol>
                | _ if list => <ul key={"list-" ++ head.id}> {drawn} </ul>
                | _ if Doc.isHeader(head) =>
                  let holds = group->Array.some(block => cellsOf(block) != None)
                  <table
                    key={"table-" ++ head.id} className={holds ? "table table--cells" : "table"}
                  >
                    <tbody> {drawn} </tbody>
                  </table>
                | _ => drawn
                }
              })
              ->React.array
            switch start {
            | None => drawn
            | Some(start) =>
              let kind = switch start.form {
              | Callout({kind}) => kind
              | _ => ""
              }
              let known = kinds->Array.find(known => known.name == kind)
              // The head is chrome: no caret enters it. A click on the label
              // shows the host's kinds, and the × of a kind the host names
              // removable removes the callout.
              <div key={"callout-" ++ start.id} className={"callout callout--" ++ kind}>
                <div className="callout__head" contentEditable=false>
                  <span
                    className="callout__label"
                    onMouseDown={event => {
                      ReactEvent.Mouse.preventDefault(event)
                      setChoosing(was => was == Some(start.id) ? None : Some(start.id))
                    }}
                  >
                    {React.string(known->Option.mapOr(kind, known => known.label))}
                  </span>
                  {choosing == Some(start.id)
                    ? <span className="callout__kinds">
                        {kinds
                        ->Array.map(({name, label}) =>
                          <span
                            key=name
                            className={name == kind
                              ? "callout__kind callout__kind--on"
                              : "callout__kind"}
                            onMouseDown={event => {
                              ReactEvent.Mouse.preventDefault(event)
                              setChoosing(_ => None)
                              apply(doc => Edit.kind(doc, ~id=start.id, ~kind=name))
                            }}
                          >
                            {React.string(label)}
                          </span>
                        )
                        ->React.array}
                      </span>
                    : React.null}
                  {editable && known->Option.mapOr(false, known => known.removable == Some(true))
                    ? <button
                        type_="button"
                        className="callout__remove"
                        ariaLabel="Remove"
                        onMouseDown=ReactEvent.Mouse.preventDefault
                        onClick={_ => apply(doc => Edit.removeCallout(doc, ~id=start.id))}
                        onKeyDown={event =>
                          switch ReactEvent.Keyboard.key(event) {
                          | "Enter" | " " =>
                            ReactEvent.Keyboard.preventDefault(event)
                            ReactEvent.Keyboard.stopPropagation(event)
                            apply(doc => Edit.removeCallout(doc, ~id=start.id))
                          | _ => ()
                          }}
                      >
                        {React.string("×")}
                      </button>
                    : React.null}
                </div>
                {drawn}
              </div>
            }
          })
          ->React.array}
        </div>
        {editable
          ? <div
              className="editor__gutter"
              style={{position: "absolute", top: "0", bottom: "0"}}
              ref={ReactDOM.Ref.domRef(gutter)}
            />
          : React.null}
        {gripped->Option.mapOr(React.null, id =>
          ReactDOM.createElement(
            "div",
            ~props=Obj.magic({
              "className": "editor__grip",
              "style": {
                "position": "absolute",
                "touchAction": "none",
                "visibility": carrying == None ? "visible" : "hidden",
              },
              "ref": ReactDOM.Ref.domRef(grip),
              "data-grip": id,
              "aria-label": "Move",
              "onPointerDown": onGripDown,
            }),
            [React.string("⠿")],
          )
        )}
        {columned->Option.mapOr(React.null, ((_, at)) =>
          ReactDOM.createElement(
            "div",
            ~props=Obj.magic({
              "className": "editor__column-grip",
              "style": {"position": "absolute", "touchAction": "none"},
              "ref": ReactDOM.Ref.domRef(columnGrip),
              "data-column-grip": Int.toString(at + 1),
              "aria-label": "Column",
              "onPointerDown": ReactEvent.Pointer.preventDefault,
              "onPointerUp": onColumnGripUp,
            }),
            [React.string("⠿")],
          )
        )}
        {shownMenu->Option.mapOr(React.null, shown => {
          let choices = switch shown {
          | Rows(_) => [
              ("Add a row above", doc => Edit.rowAbove(doc, ~id=mint())),
              ("Add a row below", doc => Edit.rowBelow(doc, ~id=mint())),
              ("Remove the row", Edit.deleteRow),
            ]
          | Columns(_) => [
              ("Add a column left", Edit.columnLeft),
              ("Add a column right", Edit.columnRight),
              ("Remove the column", Edit.deleteColumn),
            ]
          }
          ReactDOM.createElement(
            "div",
            ~props=Obj.magic({
              "key": switch shown {
              | Rows(_) => "rows"
              | Columns(_) => "columns"
              },
              "className": "editor__menu",
              "style": {"position": "absolute"},
              "ref": ReactDOM.Ref.domRef(menuElement),
              "data-menu": switch shown {
              | Rows(_) => "rows"
              | Columns(_) => "columns"
              },
              "role": "menu",
            }),
            choices->Array.map(((label, edit)) =>
              <button
                key=label
                type_="button"
                role="menuitem"
                onMouseDown=ReactEvent.Mouse.preventDefault
                onClick={_ => choose(shown, edit)}
              >
                {React.string(label)}
              </button>
            ),
          )
        })}
        {carrying->Option.mapOr(React.null, ({id}) =>
          ReactDOM.createElement(
            "div",
            ~props=Obj.magic({
              "key": id,
              "className": "editor editor__ghost",
              "style": {"position": "fixed", "pointerEvents": "none"},
              "ref": ReactDOM.Ref.domRef(ghost),
              "data-ghost": "",
            }),
            [],
          )
        )}
        {landing->Option.mapOr(React.null, place => {
          let (side, id) = switch place {
          | Edit.Above(id) => ("data-above", id)
          | Below(id) => ("data-below", id)
          }
          let props = Dict.fromArray([
            ("className", Obj.magic("editor__line")),
            ("style", Obj.magic({"position": "absolute"})),
            ("ref", Obj.magic(ReactDOM.Ref.domRef(line))),
            (side, Obj.magic(id)),
          ])
          ReactDOM.createElement("div", ~props=Obj.magic(props), [])
        })}
      </div>
      {box}
      {pane}
      {card}
      {version}
    </>
  }
}
