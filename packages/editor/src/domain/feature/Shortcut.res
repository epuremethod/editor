// A shortcut turns what a person typed into the edit it stands for: `## `
// at the start of a paragraph into a heading, `**open**` into bold. It is a
// pure function of the input: the document before it and after it, the
// block it typed in, what it inserted and where the caret is. It answers a
// new document, or nothing. The host gives the editor its shortcuts in
// order, and after an input that inserted text the first that answers
// wins. A backspace right after gives back the text as typed.

type typed = {
  before: Doc.t,
  doc: Doc.t,
  block: Doc.id,
  inserted: string,
  caret: int,
  mint: unit => Doc.id,
  mintAtom: unit => Doc.id,
}

type t = typed => option<Doc.t>

// What Enter inserts, as a shortcut sees it.
let newline = "\n"

let none: Doc.text = {text: "", marks: []}

// The block typed in, with its new content in place and the caret at
// `caret`, taking `pending`.
let placed = (typed: typed, content: Doc.text, ~caret, ~pending): Doc.t => {
  let doc = Edit.replace(typed.doc, Edit.indexOf(typed.doc, typed.block), content)
  let point: Doc.point = {block: typed.block, offset: caret}
  {...doc, selection: Some({anchor: point, focus: point, pending})}
}

// The document with `marker` removed, when it is the whole text before the
// caret in a paragraph and Enter did not fire it. A shortcut for a form or
// an embed starts here.
let marker = (typed: typed, marker: string): option<Doc.t> =>
  switch Doc.block(typed.doc, typed.block) {
  | _ if typed.inserted == newline => None
  | Some({form: Paragraph, content})
    if content.text->String.slice(~start=0, ~end=typed.caret) == marker =>
    let content = Runs.splice(content, ~from=0, ~to=typed.caret, ~inserted=none)
    Some(placed(typed, content, ~caret=0, ~pending=[]))
  | _ => None
  }

// The shortcut that turns a paragraph whose text starts with `marker` into
// a block of `form`.
let prefix = (~marker as written, ~form: Doc.form): t =>
  typed => marker(typed, written)->Option.map(doc => Edit.form(doc, ~form))

let first = (shortcuts: array<t>): t =>
  typed => shortcuts->Array.findMap(shortcut => shortcut(typed))

let heading = first(
  [1, 2, 3]->Array.map(level =>
    prefix(~marker="#"->String.repeat(level) ++ " ", ~form=Heading(level))
  ),
)

let item = first([prefix(~marker="- ", ~form=Item), prefix(~marker="* ", ~form=Item)])

// A number, a dot and a space, the whole text before the caret in a
// paragraph, make a numbered item. It starts a list at that number, or
// takes the next number under a numbered item.
let numberTyped = /^(\d{1,9})\. $/

let numbered: t = typed =>
  switch Doc.block(typed.doc, typed.block) {
  | Some({content}) =>
    let before = content.text->String.slice(~start=0, ~end=typed.caret)
    numberTyped
    ->RegExp.exec(before)
    ->Option.flatMap(found => found->RegExp.Result.matches->Array.getUnsafe(0))
    ->Option.flatMap(Int.fromString(_))
    ->Option.flatMap(number =>
      marker(typed, before)->Option.map(doc => Edit.form(doc, ~form=Numbered({number, box: None})))
    )
  | None => None
  }

// A footnote's prefix, `[^label]: `, the whole text before the caret in a
// paragraph, makes the paragraph the definition of that footnote.
let footnote: t = typed =>
  switch Doc.block(typed.doc, typed.block) {
  | Some({content}) =>
    let before = content.text->String.slice(~start=0, ~end=typed.caret)
    switch Form.footnoted(before) {
    | Some((form, "")) => marker(typed, before)->Option.map(doc => Edit.form(doc, ~form))
    | _ => None
    }
  | None => None
  }

// The boxes that make a task, and whether each makes it done.
let boxes = [("[]", false), ("[ ]", false), ("[x]", true)]

// A box and a space, the whole text before the caret in a paragraph, an
// item or a numbered item, make it a task, open or done. Enter after the
// box, at the end of the block, makes it too.
let task: t = typed =>
  switch Doc.block(typed.doc, typed.block) {
  | _ if Doc.isBlock(typed.doc) => None
  | Some({form: (Paragraph | Item | Numbered({box: None})) as form, content}) =>
    let before = content.text->String.slice(~start=0, ~end=typed.caret)
    let enter = typed.inserted == newline
    boxes
    ->Array.find(((box, _)) =>
      enter ? before == box && typed.caret == content.text->String.length : before == box ++ " "
    )
    ->Option.map(((_, done)) => {
      let content = Runs.splice(content, ~from=0, ~to=typed.caret, ~inserted=none)
      let form = switch form {
      | Numbered(numbered) => Doc.Numbered({...numbered, box: Some(done)})
      | _ => Task(done)
      }
      let doc = placed(typed, content, ~caret=0, ~pending=[])
      Edit.update(doc, Edit.indexOf(doc, typed.block), block => {...block, form})
    })
  | _ => None
  }

// A closing run of `char` that ends the insertion and an opening run
// before it, both of `size` and both flanking as the reader's runs do, turn
// the span between into `kind`. The nearest run that can open decides: of
// another size, nothing fires, so `**open*` waits for its second star. A
// dead key, such as the backtick on US International, arrives with the key
// that ended it, so one character may follow the closing run and stays
// after the span.
let span = (typed: typed, ~char, ~size, ~kind: Doc.kind): option<Doc.t> => {
  let last = typed.inserted->String.lastIndexOf(char)
  let after = typed.inserted->String.length - 1 - last
  switch Doc.block(typed.doc, typed.block) {
  | Some({content}) if last >= 0 && after <= 1 =>
    let text = content.text
    let at = offset => text->String.charAt(offset)
    let code = offset => Runs.has(Runs.at(content, offset), Code)
    let caret = typed.caret - after
    let rec back = index =>
      index > 0 && at(index - 1) == char && !code(index - 1) ? back(index - 1) : index
    let close = back(caret)
    // A newline parts two cells of a table: no run pairs across it.
    let opens = (start, stop) =>
      char == "`" || Pair.first(Inline.flanks(~char, ~previous=at(start - 1), ~following=at(stop)))
    let closes =
      char == "`" ||
        Pair.second(Inline.flanks(~char, ~previous=at(close - 1), ~following=at(caret)))
    // The nearest run of `char` before `stop`, as its start and its end.
    let rec opener = stop =>
      if stop <= 0 || at(stop - 1) == Fields.separator {
        None
      } else if at(stop - 1) == char && !code(stop - 1) {
        let start = back(stop)
        opens(start, stop) ? Some((start, stop)) : opener(start)
      } else {
        opener(stop - 1)
      }
    switch caret - close == size && !code(caret - 1) && closes ? opener(close - 1) : None {
    | Some((start, stop)) if stop - start == size && stop < close =>
      let content = Runs.splice(content, ~from=close, ~to=caret, ~inserted=none)
      let content = Runs.splice(content, ~from=start, ~to=stop, ~inserted=none)
      let end = close - size
      let content = Runs.add(content, ~from=start, ~to=end, kind)
      let pending =
        typed.doc.blocks
        ->Array.find(block => block.id == typed.block)
        ->Option.mapOr([], block => Runs.at(block.content, start))
        ->Array.filter(other => other != kind)
      Some(placed(typed, content, ~caret=end + after, ~pending))
    | _ => None
    }
  | _ => None
  }
}

// A closing marker typed at the end of a run of its mark ends the run and is
// not inserted: one `_` or `*` ends italic, two end bold, and a backtick
// ends a code span. Italic decides
// first, so in a bold italic run a `_` ends only the italic.
let ending = (typed: typed, ~size, ~kind: Doc.kind): option<Doc.t> =>
  switch Doc.block(typed.doc, typed.block) {
  | Some({content}) if typed.inserted == "*" || typed.inserted == "_" =>
    let start = typed.caret - size
    let carries = offset => {
      let kinds = Runs.at(content, offset)
      Runs.has(kinds, kind) && !Runs.has(kinds, Code)
    }
    let markers =
      start > 0 &&
      carries(start - 1) &&
      Array.fromInitializer(~length=size, index => start + index)->Array.every(offset =>
        content.text->String.charAt(offset) == typed.inserted && carries(offset)
      )
    if markers && !Runs.has(Runs.at(content, typed.caret), kind) {
      let pending =
        typed.doc.selection
        ->Option.mapOr(Runs.at(content, typed.caret - 1), selection => selection.pending)
        ->Array.filter(other => other != kind)
      let content = Runs.splice(content, ~from=start, ~to=typed.caret, ~inserted=none)
      Some(placed(typed, content, ~caret=start, ~pending))
    } else {
      None
    }
  | _ => None
  }

// A backtick typed at the end of a code span ends the span and is not
// inserted. A dead backtick arrives with the key that ended it, which
// stays after the span as plain text.
let codeEnding: t = typed =>
  switch Doc.block(typed.doc, typed.block) {
  | Some({content})
    if typed.inserted->String.startsWith("`") && typed.inserted->String.length <= 2 =>
    let start = typed.caret - typed.inserted->String.length
    let code = offset => Runs.has(Runs.at(content, offset), Code)
    let typedIn = Array.fromInitializer(~length=typed.inserted->String.length, index =>
      start + index
    )
    if start > 0 && code(start - 1) && typedIn->Array.every(code) && !code(typed.caret) {
      let after = typed.inserted->String.slice(~start=1)
      let pending =
        typed.doc.selection
        ->Option.mapOr(Runs.at(content, typed.caret - 1), selection => selection.pending)
        ->Array.filter(other => other != Code)
      let content = Runs.splice(
        content,
        ~from=start,
        ~to=typed.caret,
        ~inserted={text: after, marks: []},
      )
      Some(placed(typed, content, ~caret=start + after->String.length, ~pending))
    } else {
      None
    }
  | _ => None
  }

let closing = first([
  typed => ending(typed, ~size=1, ~kind=Italic),
  typed => ending(typed, ~size=2, ~kind=Bold),
  codeEnding,
])

let bold = first([
  typed => span(typed, ~char="*", ~size=2, ~kind=Bold),
  typed => span(typed, ~char="_", ~size=2, ~kind=Bold),
])

let italic = first([
  typed => span(typed, ~char="*", ~size=1, ~kind=Italic),
  typed => span(typed, ~char="_", ~size=1, ~kind=Italic),
])

let code: t = typed => span(typed, ~char="`", ~size=1, ~kind=Code)

// Three colons, one of the host's `kinds` and a space, at the start of a
// paragraph outside a callout, make the paragraph a callout's start: its
// author and its date are empty, the caret goes into the author, and the
// text after the caret goes into the callout's first block, minted. Enter
// after the kind, at the end of the paragraph, makes it too.
let callout = (~kinds: array<string>): t =>
  typed =>
    switch Doc.block(typed.doc, typed.block) {
    | _ if Doc.isBlock(typed.doc) => None
    | Some({form: Paragraph, content} as here) if !Doc.isIn(here) =>
      let before = content.text->String.slice(~start=0, ~end=typed.caret)
      let enter = typed.inserted == newline
      kinds
      ->Array.find(kind =>
        enter
          ? before == `::: ${kind}` && typed.caret == content.text->String.length
          : before == `::: ${kind} `
      )
      ->Option.map(kind => {
        let index = Edit.indexOf(typed.doc, typed.block)
        let rest = Runs.slice(content, ~from=typed.caret, ~to=content.text->String.length)
        let id = typed.mint()
        let blocks = [
          {
            ...here,
            form: Callout({kind, rest: ""}),
            content: {text: Fields.separator, marks: []},
          },
          {Doc.id, form: Paragraph, content: rest, inCallout: true},
        ]
        {
          ...Edit.splice(typed.doc, ~from=index, ~to=index + 1, blocks),
          selection: Edit.caret(typed.block, 0, []),
        }
      })
    | _ => None
    }

// Three colons and a name the host declares in `colons`, the whole text of
// a paragraph outside a callout, make a display block of the host's format.
// A space after the name makes it at once, with `::: name` as its first
// line. Enter after the name and its rest, such as a title, keeps the rest.
// The block's source closes with `:::`, and the host's rule edits it.
let colon = (~colons: dict<string>): t =>
  typed =>
    switch Doc.block(typed.doc, typed.block) {
    | _ if Doc.isBlock(typed.doc) => None
    | Some({form: Paragraph, content} as here)
      if !Doc.isIn(here) && typed.caret == content.text->String.length =>
      let enter = typed.inserted == newline
      let line = enter ? content.text : content.text->String.trimEnd
      let opened = enter
        ? /^::: ([^\s:]+)(?: .*)?$/->RegExp.exec(line)
        : /^::: ([^\s:]+)$/->RegExp.exec(line)
      let spaced = enter || content.text == line ++ " "
      opened
      ->Option.filter(_ => spaced)
      ->Option.flatMap(found => found->RegExp.Result.matches->Array.getUnsafe(0))
      ->Option.flatMap(name => colons->Dict.get(name))
      ->Option.map(format =>
        Edit.embed(
          placed(typed, none, ~caret=0, ~pending=[]),
          ~atom=typed.mintAtom(),
          ~block=typed.mint(),
          ~format,
          ~value=String(line ++ "\n\n:::"),
          ~uses=[],
        )
      )
    | _ => None
    }

// Three backticks and a language, the whole text of a paragraph, then
// Enter, make the paragraph a code block with the caret in its code.
let fence: t = typed =>
  switch Doc.block(typed.doc, typed.block) {
  | _ if Doc.isBlock(typed.doc) || typed.inserted != newline => None
  | Some({form: Paragraph, content}) if typed.caret == content.text->String.length =>
    /^```([^\s`]*)$/
    ->RegExp.exec(content.text)
    ->Option.map(found => {
      let language = found->RegExp.Result.matches->Array.getUnsafe(0)->Option.getOr("")
      let index = Edit.indexOf(typed.doc, typed.block)
      let code = (here: Doc.block) => {
        ...here,
        form: Code({fence: "```"}),
        content: {text: language ++ Fields.separator, marks: []},
      }
      {
        ...Edit.update(typed.doc, index, code),
        selection: Edit.caret(typed.block, language->String.length + 1, []),
      }
    })
  | _ => None
  }

// Three dashes or more, the whole text of a paragraph, then Enter, make the
// paragraph a rule, and a paragraph under it takes the caret.
let rule: t = typed =>
  switch Doc.block(typed.doc, typed.block) {
  | _ if Doc.isBlock(typed.doc) || typed.inserted != newline => None
  | Some({form: Paragraph, content})
    if typed.caret == content.text->String.length && /^-{3,}$/->RegExp.test(content.text) =>
    let index = Edit.indexOf(typed.doc, typed.block)
    let doc = Edit.update(typed.doc, index, here => {...here, form: Rule, content: none})
    Some(Edit.paragraphAfter(doc, index, ~id=typed.mint()))
  | _ => None
  }

// The paragraph at `index` made a table with these titles. `rows` come after
// it, and the caret is the last argument's.
let made = (doc: Doc.t, index, cells: array<Doc.text>, ~rows, ~caret) => {
  let here = Edit.blockAt(doc, index)
  let header = {
    ...here,
    form: Table({aligns: cells->Array.map(_ => Doc.Natural)}),
    content: Fields.joined(cells),
  }
  {...Edit.splice(doc, ~from=index, ~to=index + 1, [header, ...rows]), selection: caret}
}

// The titles of the line the caret ends, when it is a whole paragraph that
// starts with a bar.
let unfinished = (doc: Doc.t, ~block, ~caret) =>
  switch Doc.block(doc, block) {
  | Some({form: Paragraph, content}) if !Doc.isBlock(doc) && caret == content.text->String.length =>
    Table.titles(content)
  | _ => None
  }

// Enter at the end of a line that starts with a bar makes a table and its
// first row.
let table: t = typed =>
  if typed.inserted != newline {
    None
  } else {
    unfinished(typed.doc, ~block=typed.block, ~caret=typed.caret)->Option.map(((titles, _)) => {
      let index = Edit.indexOf(typed.doc, typed.block)
      let here = Edit.blockAt(typed.doc, index)
      let id = typed.mint()
      let row = {
        Doc.id,
        form: Row,
        content: Table.empty(titles->Array.length),
        inCallout: ?here.inCallout,
      }
      made(typed.doc, index, titles, ~rows=[row], ~caret=Edit.caret(id, 0, []))
    })
  }

// A bar and a space on an empty line make a table of one cell.
let bar: t = typed =>
  switch Doc.block(typed.doc, typed.block) {
  | Some({form: Paragraph, content: {text: "| "}}) if !Doc.isBlock(typed.doc) && typed.caret == 2 =>
    let index = Edit.indexOf(typed.doc, typed.block)
    Some(made(typed.doc, index, [{text: "", marks: []}], ~rows=[], ~caret=Edit.caret(typed.block, 0, [])))
  | _ => None
  }

let markdown = [
  heading,
  item,
  numbered,
  task,
  footnote,
  fence,
  rule,
  table,
  bar,
  closing,
  bold,
  italic,
  code,
]

// A block editor's own: a block editor takes no form.
let block = [closing, bold, italic, code]

// The browser's input, as `Edit.input` takes it, then the shortcuts in
// order, when the input inserted text at a caret: a deletion, a
// replacement over a selection and a paste fire none.
let input = (doc: Doc.t, ~text, ~anchor, ~focus, ~shortcuts: array<t>, ~mint, ~mintAtom): Doc.t => {
  let typed = {...Edit.input(doc, ~text, ~anchor, ~focus), shortcut: ?None}
  switch (doc.selection, typed.selection) {
  | (Some(was), Some(now))
    if Edit.collapsed(was) &&
    Edit.collapsed(now) &&
    was.focus.block == now.focus.block &&
    !Edit.plainHolds(doc, was.focus) =>
    let block = was.focus.block
    let from = was.focus.offset
    let caret = now.focus.offset
    let old = Doc.block(doc, block)->Option.mapOr("", block => block.content.text)
    let inserted = text->String.slice(~start=from, ~end=caret)
    let insertion =
      caret > from &&
        old->String.slice(~start=0, ~end=from) ++ inserted ++ old->String.slice(~start=from) == text
    switch insertion
      ? first(shortcuts)({before: doc, doc: typed, block, inserted, caret, mint, mintAtom})
      : None {
    | Some(made) => {...made, shortcut: {typed, made}}
    | None => typed
    }
  | _ => typed
  }
}

// The line the caret is in, as the browser left it, with the selection
// inside the line: the whole block of prose, or one line of a block with
// fields, whose other lines stay. A range across cells goes first, as the
// view takes it before the browser types.
let typed = (doc: Doc.t, ~line, ~anchor, ~focus, ~shortcuts, ~mint, ~mintAtom): Doc.t => {
  let doc = Edit.crossesCells(doc) ? Edit.deleteBackward(doc) : doc
  let (text, start) = switch doc.selection {
  | Some({focus}) => Edit.lineInto(Edit.blockOf(doc, focus.block), ~offset=focus.offset, ~line)
  | None => (line, 0)
  }
  input(doc, ~text, ~anchor=start + anchor, ~focus=start + focus, ~shortcuts, ~mint, ~mintAtom)
}

// Enter, as a shortcut sees it: a newline typed at a caret outside a start
// and a code block. The first shortcut that answers wins, and a backspace
// right after gives back the document before the Enter. When none answers,
// the block splits under `id`.
let enter = (doc: Doc.t, ~id: Doc.id, ~shortcuts: array<t>, ~mintAtom): Doc.t =>
  switch doc.selection {
  | Some({focus} as selection) if Edit.collapsed(selection) && !Edit.plainHolds(doc, focus) =>
    let typed = {
      before: doc,
      doc,
      block: focus.block,
      inserted: newline,
      caret: focus.offset,
      mint: () => id,
      mintAtom,
    }
    switch first(shortcuts)(typed) {
    | Some(made) => {...made, shortcut: {typed: {...doc, shortcut: ?None}, made}}
    | None => Edit.split(doc, ~id)
    }
  | _ => Edit.split(doc, ~id)
  }

// Tab at the end of a line that starts with a bar makes the table, with the
// caret at the end of its last cell, or in a new cell after a closing bar. A
// backspace right after gives back the line. Anywhere else it is `Edit.tab`.
let tab = (doc: Doc.t, ~id: Doc.id): Doc.t =>
  switch doc.selection {
  | Some({focus} as selection) if Edit.collapsed(selection) =>
    switch unfinished(doc, ~block=focus.block, ~caret=focus.offset) {
    | Some((titles, closed)) =>
      let cells = closed ? titles->Array.concat([none]) : titles
      let text = Fields.joined(cells).text
      let index = Edit.indexOf(doc, focus.block)
      let result = made(
        doc,
        index,
        cells,
        ~rows=[],
        ~caret=Edit.caret(focus.block, text->String.length, []),
      )
      {...result, shortcut: {typed: {...doc, shortcut: ?None}, made: result}}
    | None => Edit.tab(doc, ~id)
    }
  | _ => Edit.tab(doc, ~id)
  }
