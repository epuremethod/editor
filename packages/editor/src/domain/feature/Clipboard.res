// Copy writes the selection as markdown with the port's writer, and paste
// reads markdown with the port's reader. So what one editor copies, another
// pastes with its forms, and another app reads it as markdown.

// Blocks and the atoms their references name, as a paste brings them.
type pasted = {blocks: array<Doc.block>, atoms: dict<Doc.atom>}

// A page that keeps nothing of a file: every block writes fresh. An inline
// atom stays a reference, since its value travels beside the markdown.
let blank = (section: Section.t): Page.t => {
  front: "",
  blocks: Dict.make(),
  tail: [],
  section,
  given: Dict.make(),
  rules: {formats: [], notations: [], ids: []},
  spelt: section.atoms
  ->Array.filterMap(({id, format, value}) =>
    switch value {
    | String(value) => Some((id, {Page.format, value, source: "{{" ++ id ++ "}}"}))
    | _ => None
    }
  )
  ->Dict.fromArray,
}

// A fragment of one line keeps the spaces before it, which part it from the
// word before it. The file's writer drops them from a paragraph.
let markdown = (doc: Doc.t) => {
  let section = Storage.write(doc, ~id="clipboard")
  let written = Page.write(blank(section), section)
  switch doc.blocks {
  | [{form: Paragraph, content: {text}}] =>
    RegExp.exec(/^ +/, text)->Option.mapOr("", RegExp.Result.fullMatch) ++ written
  | _ => written
  }
}

// Selected cells as a table of their own: the first of their rows is its
// header, with the alignments of their columns.
let cellsSlice = (doc: Doc.t, {top, bottom, left, right}: Edit.cells): Doc.t => {
  let aligns = switch Edit.blockAt(doc, Edit.headerOf(doc, top)).form {
  | Table({aligns}) => aligns->Array.slice(~start=left, ~end=right + 1)
  | _ => []
  }
  let blocks =
    doc.blocks
    ->Array.slice(~start=top, ~end=bottom + 1)
    ->Array.mapWithIndex((block, at): Doc.block => {
      id: block.id,
      form: at == 0 ? Table({aligns: aligns}) : Row,
      content: Table.span(block.content, ~left, ~right),
    })
  {...doc, blocks, selection: None, editing: None, shortcut: ?None}
}

// The blocks a selection covers from end to end. A selection inside one
// block of prose gives its runs, with no form, unless the block is whole. A
// code block, a table and a callout's start come whole unless the
// selection stays inside one of them. Rows that start the selection take
// their table's header first, so they write as one table.
let blocksSlice = (doc: Doc.t, selection: Doc.selection): Doc.t => {
  let (start, stop) = Edit.ordered(doc, selection)
  let from = Edit.indexOf(doc, start.block)
  let to = Edit.indexOf(doc, stop.block)
  let blocks =
    doc.blocks
    ->Array.slice(~start=from, ~end=to + 1)
    ->Array.mapWithIndex((block, at) => {
      let index = from + at
      let whole = from != to && Behavior.fields(block.form) != None
      let lo = index == from && !whole ? start.offset : 0
      let hi = index == to && !whole ? stop.offset : block.content.text->String.length
      let content = Runs.slice(block.content, ~from=lo, ~to=hi)
      from == to && !Behavior.whole(block.form)
        ? {...block, form: Paragraph, content, inCallout: ?None}
        : {...block, content}
    })
  let header =
    from != to && Doc.isRow(Edit.blockAt(doc, from))
      ? [Edit.blockAt(doc, Edit.headerOf(doc, from))]
      : []
  Edit.settle({
    ...doc,
    blocks: header->Array.concat(blocks),
    selection: None,
    editing: None,
    shortcut: ?None,
  })
}

// The blocks a selection covers, as a document of their own. Selected cells
// give a table of their own.
let slice = (doc: Doc.t, selection: Doc.selection): Doc.t =>
  switch Edit.cellsOf(doc, selection) {
  | Some(cells) => cellsSlice(doc, cells)
  | None => blocksSlice(doc, selection)
  }

// What a copy writes: the selection as markdown, or the row of a rule that
// a caret holds. Any other caret copies nothing.
let copy = (doc: Doc.t): option<string> =>
  switch doc.selection {
  | Some(selection) if Edit.collapsed(selection) =>
    Edit.heldAlone(doc)->Option.map(id => Form.write(Edit.blockOf(doc, id).form, ""))
  | Some(selection) =>
    let (start, stop) = Edit.ordered(doc, selection)
    let block = Edit.blockOf(doc, start.block)
    let cells = Edit.cellsOf(doc, selection) != None
    if !cells && start.block == stop.block && Behavior.fields(block.form) != None {
      Some(block.content.text->String.slice(~start=start.offset, ~end=stop.offset))
    } else {
      Some(markdown(slice(doc, selection)))
    }
  | None => None
  }

// Markdown, read into blocks. Each line of prose is a paragraph, as text
// from another app means it. `kinds` are the host's callouts, and `blocks`
// its own `:::` blocks with their format.
// A fragment of one line of prose keeps the spaces before it, which part it
// from the word before the caret. The reader drops them from a paste.
let read = (text: string, ~kinds: array<string>, ~blocks as owned: dict<string>): pasted => {
  let page = Page.read(text, ~kinds, ~blocks=owned, ~single=true)
  let doc = Storage.read(page.section)
  let line = !(text->String.trimEnd->String.includes("\n"))
  let blocks = switch (RegExp.exec(/^( {1,3})\S/, text), doc.blocks) {
  | (Some(found), [block]) if line && block.form == Paragraph =>
    let spaces = found->RegExp.Result.matches->Array.getUnsafe(0)->Option.getOr("")
    [
      {
        ...block,
        content: Runs.splice(block.content, ~from=0, ~to=0, ~inserted=Edit.plain(spaces)),
      },
    ]
  | _ => doc.blocks
  }
  {blocks, atoms: doc.atoms}
}

// Pastes blocks and the atoms their references name at the caret. `mint`
// and `mintAtoms` give that many new ids of blocks and of atoms.
let pasteBlocks = (
  doc: Doc.t,
  {blocks, atoms}: pasted,
  ~mint: int => array<Doc.id>,
  ~mintAtoms: int => array<Doc.id>,
): Doc.t => {
  let atomIds = mintAtoms(
    Edit.adopted(doc, ~blocks=blocks->Array.map(block => block.content), ~atoms)->Array.length,
  )
  Edit.paste(doc, ~blocks, ~ids=mint(blocks->Array.length + 1), ~atomIds, ~atoms)
}

// Pastes markdown at the caret. Into a code block it goes as text, and a
// block editor reads each line as its inline marks only. `mint` and
// `mintAtoms` give that many new ids of blocks and of atoms.
let paste = (
  doc: Doc.t,
  text: string,
  ~kinds: array<string>,
  ~blocks as owned: dict<string>,
  ~mint: int => array<Doc.id>,
  ~mintAtoms: int => array<Doc.id>,
): Doc.t => {
  let text = text->String.replaceAll("\r\n", "\n")
  let inCode = doc.selection->Option.mapOr(false, ({focus}) => Edit.codeHolds(doc, focus))
  if inCode {
    Edit.paste(doc, ~blocks=[Edit.loose(Edit.plain(text))], ~ids=[])
  } else if Doc.isBlock(doc) {
    let blocks =
      text
      ->String.split("\n")
      ->Array.map(line => Edit.loose(Inline.read(line, ~notation=false, ~references=false).text))
    Edit.paste(doc, ~blocks, ~ids=[])
  } else {
    pasteBlocks(doc, read(text, ~kinds, ~blocks=owned), ~mint, ~mintAtoms)
  }
}
