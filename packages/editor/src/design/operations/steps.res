open EpureVitest

// One `given` for every operation fixture: the document before, the act, and
// the document after, all three in the notation. Ids are compared only when
// the `after` names one, so a scenario about identity says so by writing it.
//
// An act is a word, with its argument in parentheses: `backspace`, `delete`,
// `enter`, `bold`, `link(/open-sets)`, `numbered`, `moveUp`, `paste(...)`,
// `insert(latex, B(x, r))`, `embed(image, src=r42)`, `use(f2.src, r57)`,
// `place(f2, {"width": "50%"})`, `focus(b, 0)`, `drop(c, above b)`, which
// carries a block as a drag of its grip does, `cells(b:0, c:14)`, which
// selects cells as a drag with Alt does, `resolve(c)`, `rowBelow`, `up`,
// `input(For every ε| there is a δ.)`, `undo`, `redo`, `copy`, `cut`,
// `paste` alone, which pastes what `copy` wrote, and `pasteText(...)`,
// whose argument is markdown as the browser hands it over. The two
// arrows, `->` and `<-`, are acts too. Several acts make a list. The
// argument of `paste` is a document in the notation, one line per pasted
// block. The argument of `input` is the line the caret is in as the
// browser left it, one line of a block: plain text and the selection,
// with no marks, since the browser knows none. `embed` takes the format
// and the atom's uses by slot; the atom's value is the empty string.

// An atom as a fixture writes it. An atom without a placement has an empty
// one.
type given = {format: string, value: JSON.t, placement?: dict<JSON.t>}

// `atoms` is the dictionary the document starts with, and `atomsAfter`
// what it holds after the acts; when absent, atoms are not compared.
// `uses` and `usesAfter` are the same for the uses, each a key and a row.
// `held` names the whole blocks the selection covers after the acts; when
// absent, they are not compared.
type example = {
  before: string,
  @as("when") when_: JSON.t,
  after: string,
  atoms?: dict<given>,
  atomsAfter?: dict<given>,
  uses?: dict<string>,
  usesAfter?: dict<string>,
  shortcuts?: array<string>,
  block?: bool,
  copied?: string,
  held?: array<Doc.id>,
}

let actLine = /^(\w+|->|<-)(?:\((.*)\))?$/s

// A new block takes the first letter no block holds, so an `after` written
// without ids reads a split as `a` then `b`.
let mintMany = (doc: Doc.t, count) => {
  let taken = doc.blocks->Array.map(block => block.id)
  let out = []
  let rec free = index => {
    let id = Notation.letter(index)
    taken->Array.includes(id) || out->Array.includes(id) ? free(index + 1) : id
  }
  for _ in 1 to count {
    out->Array.push(free(0))
  }
  out
}

let mint = (doc: Doc.t) => mintMany(doc, 1)->Array.getUnsafe(0)

// The harness's one rule for what enters: a format with a widget skips,
// and video is the format with a widget in the fixtures.
let enters: Edit.enters = atom => atom.format != "video"

// The atoms of a scenario, with the box's caret: a pipe in an atom's
// string value is the caret, and the atom with it is the one being edited.
let atomsOf = (given: option<dict<given>>): (dict<Doc.atom>, option<Doc.editing>) => {
  let atoms = Dict.make()
  let editing = ref(None)
  given
  ->Option.getOr(Dict.make())
  ->Dict.forEachWithKey((given, id) => {
    let atom: Doc.atom = {
      format: given.format,
      value: given.value,
      placement: given.placement->Option.getOr(Dict.make()),
    }
    switch atom.value {
    | String(text) if text->String.includes("|") =>
      if editing.contents != None {
        panic("one atom at most holds the caret")
      }
      editing := Some({Doc.atom: id, offset: text->String.indexOf("|")})
      atoms->Dict.set(id, {...atom, value: String(text->String.replace("|", ""))})
    | _ => atoms->Dict.set(id, atom)
    }
  })
  (atoms, editing.contents)
}

// The uses of a scenario, in the order it writes them.
let usesOf = (given: option<dict<string>>): array<Doc.use> =>
  given->Option.getOr(Dict.make())->Dict.toArray

// A minted atom takes `e1`, `e2` and on, skipping ids the document holds.
let mintAtoms = (doc: Doc.t, count) => {
  let out = []
  let n = ref(1)
  while out->Array.length < count {
    let id = `e${Int.toString(n.contents)}`
    if !(doc.atoms->Dict.has(id)) {
      out->Array.push(id)
    }
    n := n.contents + 1
  }
  out
}

// An argument of two parts, parted by the first comma and space:
// `edit(a8f1, U \\in \\tau)`.
let twoParts = (argument: string, ~act) =>
  switch argument->String.indexOf(", ") {
  | -1 => panic(`${act} takes two arguments: ${act}(a, b)`)
  | at => (argument->String.slice(~start=0, ~end=at), argument->String.slice(~start=at + 2))
  }

// A point as `cells` writes it: the block and the offset, `c:14`.
let pointOf = (written: string): Doc.point =>
  switch written->String.split(":") {
  | [block, offset] =>
    switch Int.fromString(offset) {
    | Some(offset) => {block, offset}
    | None => panic(`A point is block:offset, not ${written}`)
    }
  | _ => panic(`A point is block:offset, not ${written}`)
  }

// Pairs as an act writes them, in order: `width=50%, rotate=90`.
let pairsOf = (written: string): array<(string, string)> =>
  written
  ->String.split(", ")
  ->Array.filter(pair => pair != "")
  ->Array.map(pair =>
    switch pair->String.indexOf("=") {
    | -1 => panic(`Pairs are key=value, not ${pair}`)
    | at => (pair->String.slice(~start=0, ~end=at), pair->String.slice(~start=at + 1))
    }
  )

// A placement as an act or a step writes it: a JSON object,
// `{"width": "50%"}`, or pairs, `width=50%, rotate=90`, where a whole number
// is a number.
let placementOf = (written: string): dict<JSON.t> =>
  switch written->String.trim->String.startsWith("{") {
  | true =>
    switch JSON.parseOrThrow(written) {
    | Object(placement) => placement
    | _ => panic(`A placement is a JSON object, not ${written}`)
    }
  | false =>
    pairsOf(written)
    ->Array.map(((key, value)) => (
      key,
      switch Int.fromString(value) {
      | Some(number) if Int.toString(number) == value => JSON.Number(Int.toFloat(number))
      | _ => JSON.String(value)
      },
    ))
    ->Dict.fromArray
  }

// Two shortcuts a client of the course would add. Its chapters own the
// level-one heading, so `# ` opens a section at level two. `$$ ` at the
// start of a paragraph makes it a display formula with an empty source.
let section = Shortcut.prefix(~marker="# ", ~form=Heading(2))

let displayMath: Shortcut.t = typed =>
  Shortcut.marker(typed, "$$ ")->Option.map(doc =>
    Edit.embed(
      doc,
      ~atom=typed.mintAtom(),
      ~block=typed.mint(),
      ~format="latex",
      ~value=String(""),
      ~uses=[],
    )
  )

// A client that draws a `::: tikz` block as a figure of its own.
let owned = Dict.fromArray([("tikz", "figure")])
let colon = Shortcut.colon(~colons=owned)

// The shortcuts a scenario names, in order. `markdown` is the core's list.
// The kinds of callout the harness's host knows.
let kinds = ["note", "proposed", "quote"]

let shortcutsOf = (names: option<array<string>>): array<Shortcut.t> =>
  names
  ->Option.getOr(["colon", "markdown", "callout"])
  ->Array.flatMap(name =>
    switch name {
    | "markdown" => Shortcut.markdown
    | "callout" => [Shortcut.callout(~kinds)]
    | "heading" => [Shortcut.heading]
    | "item" => [Shortcut.item]
    | "numbered" => [Shortcut.numbered]
    | "bold" => [Shortcut.bold]
    | "italic" => [Shortcut.italic]
    | "code" => [Shortcut.code]
    | "fence" => [Shortcut.fence]
    | "section" => [section]
    | "displayMath" => [displayMath]
    | "colon" => [colon]
    | other => panic(`The shortcut ${other} is not known`)
    }
  )

let act = (doc: Doc.t, said: string, ~shortcuts=Shortcut.markdown, ~block as lone=false) => {
  let (name, argument) = switch actLine->RegExp.exec(said->String.trim) {
  | Some(found) =>
    let matches = found->RegExp.Result.matches
    (matches->Array.getUnsafe(0)->Option.getOr(""), matches->Array.get(1)->Option.flatMap(x => x))
  | None => panic(`The act ${said} does not read as a word with an argument`)
  }
  switch (name, argument) {
  | ("backspace", None) => Edit.deleteBackward(doc)
  | ("delete", None) => Edit.deleteForward(doc)
  | ("heading", Some(level)) =>
    switch Int.fromString(level) {
    | Some(level) => Edit.form(doc, ~form=Heading(level))
    | None => panic("heading takes its level: heading(2)")
    }
  | ("paragraph", None) => Edit.form(doc, ~form=Paragraph)
  | ("item", None) => Edit.form(doc, ~form=Item)
  | ("numbered", None) => Edit.form(doc, ~form=Numbering.first)
  | ("display", None) => Edit.form(doc, ~form=Display)
  | ("edit", Some(argument)) =>
    let (id, text) = twoParts(argument, ~act="edit")
    Edit.edit(doc, ~id, ~text)
  | ("insert", Some(argument)) =>
    let (format, text) = twoParts(argument, ~act="insert")
    Edit.insert(doc, ~id=mintAtoms(doc, 1)->Array.getUnsafe(0), ~format, ~value=String(text))
  | ("embed", Some(argument)) =>
    let (format, uses) = twoParts(argument, ~act="embed")
    Edit.embed(
      doc,
      ~atom=mintAtoms(doc, 1)->Array.getUnsafe(0),
      ~block=mint(doc),
      ~format,
      ~value=String(""),
      ~uses=pairsOf(uses),
    )
  | ("use", Some(argument)) =>
    let (key, row) = twoParts(argument, ~act="use")
    Edit.use(doc, ~key, ~row)
  | ("place", Some(argument)) =>
    let (id, placement) = twoParts(argument, ~act="place")
    Edit.place(doc, ~id, ~placement=placementOf(placement))
  | ("focus", Some(argument)) =>
    let (block, offset) = twoParts(argument, ~act="focus")
    switch Int.fromString(offset) {
    | Some(offset) => Edit.focus(doc, {block, offset})
    | None => panic("focus takes a block and an offset: focus(b, 0)")
    }
  | ("drop", Some(argument)) =>
    let (id, place) = twoParts(argument, ~act="drop")
    switch place->String.split(" ") {
    | ["above", target] => Edit.drop(doc, ~id, ~place=Above(target))
    | ["below", target] => Edit.drop(doc, ~id, ~place=Below(target))
    | _ => panic("drop takes a block and a place: drop(c, above b) or drop(c, below b)")
    }
  | ("cells", Some(argument)) =>
    let (anchor, focus) = twoParts(argument, ~act="cells")
    Edit.selectCells(doc, ~anchor=pointOf(anchor), ~focus=pointOf(focus))
  | ("click", Some(block)) =>
    let {doc: placed} = Notation.read(block, ~plain=true)
    switch (doc.selection, placed.selection) {
    | (Some({focus: {block: id}}), Some({focus: {offset}})) =>
      Edit.select(doc, ~anchor={block: id, offset}, ~focus={block: id, offset})
    | (None, Some({focus: {offset}})) =>
      let id = (doc.blocks->Array.getUnsafe(0)).id
      Edit.select(doc, ~anchor={block: id, offset}, ~focus={block: id, offset})
    | _ => panic("click takes the block's plain text with the caret where the click lands")
    }
  | ("enter", None) =>
    Shortcut.enter(
      doc,
      ~id=mint(doc),
      ~shortcuts,
      ~mintAtom=() => mintAtoms(doc, 1)->Array.getUnsafe(0),
    )
  | ("cmdEnter", None) => Edit.below(doc, ~id=mint(doc))
  | ("tab", None) => Shortcut.tab(doc, ~id=mint(doc))
  | ("up", None) => Edit.up(doc)
  | ("down", None) => Edit.down(doc)
  | ("rowBelow", None) => Edit.rowBelow(doc, ~id=mint(doc))
  | ("shiftEnter", None) => Edit.lineBreak(doc, ~id=mint(doc))
  | ("rowAbove", None) => Edit.rowAbove(doc, ~id=mint(doc))
  | ("columnRight", None) => Edit.columnRight(doc)
  | ("columnLeft", None) => Edit.columnLeft(doc)
  | ("deleteRow", None) => Edit.deleteRow(doc)
  | ("deleteColumn", None) => Edit.deleteColumn(doc)
  | ("shiftTab", None) => Edit.shiftTab(doc)
  | ("shiftUp", None) => Edit.shiftUp(doc)
  | ("shiftDown", None) => Edit.shiftDown(doc)
  | ("shiftLeft", None) => Edit.shiftLeft(doc)
  | ("shiftRight", None) => Edit.shiftRight(doc)
  | ("cmdShiftLeft", None) => Edit.cmdShiftLeft(doc)
  | ("cmdShiftRight", None) => Edit.cmdShiftRight(doc)
  | ("kind", Some(kind)) => Edit.kindHere(doc, ~kind)
  | ("resolve", Some(id)) => Edit.removeCallout(doc, ~id)
  | ("moveUp", None) => Edit.moveUp(doc)
  | ("moveDown", None) => Edit.moveDown(doc)
  | ("paste", Some(source)) =>
    let {doc: pasted} = Notation.read(source, ~block=lone)
    Clipboard.pasteBlocks(
      doc,
      {blocks: pasted.blocks, atoms: doc.atoms},
      ~mint=count => mintMany(doc, count),
      ~mintAtoms=count => mintAtoms(doc, count),
    )
  | ("pasteText", Some(text)) =>
    Clipboard.paste(
      doc,
      text,
      ~blocks=[{colons: owned, kinds: kinds->Array.map(name => {Blocks.name, label: name})}],
      ~mint=count => mintMany(doc, count),
      ~mintAtoms=count => mintAtoms(doc, count),
    )
  | ("->", None) => Edit.right(doc, ~enters)
  | ("<-", None) => Edit.left(doc, ~enters)
  | ("escape", None) => Edit.leave(doc)
  | ("bold", None) => Edit.toggle(doc, ~mark="bold")
  | ("italic", None) => Edit.toggle(doc, ~mark="italic")
  | ("code", None) => Edit.toggle(doc, ~mark="code")
  | ("link", Some(href)) => Edit.link(doc, ~href)
  | ("input", Some(block)) =>
    switch Notation.read(block, ~plain=true).doc {
    | {blocks: [{content: {text}}], selection: Some({anchor, focus})} =>
      Shortcut.typed(
        doc,
        ~line=text,
        ~anchor=anchor.offset,
        ~focus=focus.offset,
        ~shortcuts,
        ~mint=() => mint(doc),
        ~mintAtom=() => mintAtoms(doc, 1)->Array.getUnsafe(0),
      )
    | {blocks: [_], selection: None} => panic("The argument of input holds a caret or a selection")
    | _ => panic("The argument of input is one block")
    }
  | ("input", None) =>
    panic("input takes the block as the browser left it: input(For every ε| there is a δ.)")
  | (other, _) => panic(`The act ${other} is not known`)
  }
}

// The acts that need more than the document: the history for undo and
// redo, and what the last copy wrote for a paste.
type session = {doc: Doc.t, history: History.t, copied: string}

let run = (state: session, said: string, ~shortcuts, ~block) => {
  let changed = doc => {
    ...state,
    doc,
    history: History.record(state.history, ~before=state.doc, ~after=doc),
  }
  switch said->String.trim {
  | "undo" =>
    switch History.undo(state.history) {
    | Some(({before}, history)) => {...state, doc: before, history}
    | None => state
    }
  | "redo" =>
    switch History.redo(state.history) {
    | Some(({after}, history)) => {...state, doc: after, history}
    | None => state
    }
  | "copy" => {...state, copied: Clipboard.copy(state.doc)->Option.getOr("")}
  | "cut" =>
    switch Clipboard.copy(state.doc) {
    | Some(copied) => {...changed(Edit.deleteBackward(state.doc)), copied}
    | None => state
    }
  | "paste" => changed(act(state.doc, `pasteText(${state.copied})`, ~shortcuts, ~block))
  | _ => changed(act(state.doc, said, ~shortcuts, ~block))
  }
}

let acts = (when_: JSON.t) =>
  switch when_ {
  | String(one) => [one]
  | Array(many) =>
    many->Array.map(item =>
      switch item {
      | String(one) => one
      | _ => panic("An act is a string")
      }
    )
  | _ => panic("`when` is an act or a list of acts")
  }

given1("an editor", (_on, example: example) => {
  let lone = example.block->Option.getOr(false)
  let before = Notation.read(example.before, ~block=lone)
  let after = Notation.read(example.after, ~block=lone)
  let labels = after.labeled
  let (atoms, editing) = atomsOf(example.atoms)
  let start = {...before.doc, atoms, uses: usesOf(example.uses), editing}
  let shortcuts = switch (example.shortcuts, lone) {
  | (None, true) => Shortcut.block
  | (names, _) => shortcutsOf(names)
  }
  let session =
    acts(example.when_)->Array.reduce({doc: start, history: History.empty, copied: ""}, (
      state,
      said,
    ) => run(state, said, ~shortcuts, ~block=lone))
  let result = session.doc
  expect(Notation.write(result, ~labels)).toBe(Notation.write(after.doc, ~labels))
  switch example.copied {
  | Some(copied) => expect(session.copied).toBe(copied)
  | None => ()
  }
  switch example.held {
  | Some(held) => expect(Edit.held(result)).toEqual(held)
  | None => ()
  }

  // A reference writes back as its characters, and a block editor writes
  // no form, so the notation alone cannot tell its text from a reference,
  // nor its paragraph from a heading.
  if lone {
    expect(result.blocks->Array.map(block => block.form)).toEqual(
      result.blocks->Array.map(_ => Doc.Paragraph),
    )
    let references = result.blocks->Array.flatMap(block =>
      block.content.marks->Array.filter(
        mark =>
          switch mark.kind {
          | Ref(_) => true
          | _ => false
          },
      )
    )
    expect(references).toEqual([])
  }
  switch example.atomsAfter {
  | Some(given) =>
    let (atoms, editing) = atomsOf(Some(given))
    expect(result.atoms).toEqual(atoms)
    expect(result.editing).toEqual(editing)
  | None => ()
  }
  switch example.usesAfter {
  | Some(given) => expect(result.uses).toEqual(usesOf(Some(given)))
  | None => ()
  }
})
