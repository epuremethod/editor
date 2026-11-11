// A markdown file as one section, and the section written back as the file.
//
// The reader gives each line a shape and knows a short list of shapes. It
// does not apply all the CommonMark block rules: lines of a shape it does not
// know stay opaque, an atom that holds their exact source. Each block keeps
// its lines, so a block that nobody edited writes back with the same bytes.

/** The format of an atom that holds lines the reader does not know. */
let format = "markdown"

type kind =
  | Text(Doc.form)
  | Opaque(string)
  /** A callout's start line. `close` is the lines after its last block, its `:::` included, and `upto` the line after them. */
  | Start({close: array<string>, upto: int})

/** A block of the file: the blank lines before it, its own lines, and whether it is in a callout. */
type kept = {gap: array<string>, lines: array<string>, kind: kind, inside: bool}

/** A block found in the file, as a range of its lines. */
type found = {start: int, end: int, kind: kind, text: string, inside: bool}

type t = {
  /** The frontmatter, with its fences and the line break after them. */
  front: string,
  blocks: dict<kept>,
  /** The blank lines after the last block. */
  tail: array<string>,
  section: Section.t,
  /** Each block's row as the editor writes it when nobody changed it. */
  given: dict<string>,
}

let frontmatter = /^---\r?\n[\s\S]*?\r?\n---[ \t]*(\r?\n|$)/

// The editor reads double braces as one of its references. In a file they
// are text, and a code span keeps its text.
let atomRefs = /(^|[^\\])\{\{/g
let escapedRefs = /\\\{\{/g

let outsideCode = (text: string, change: string => string) => {
  let span = /(`+)[\s\S]*?[^`]\1(?!`)|(`+)\2(?!`)/g
  let out = ref("")
  let at = ref(0)
  let rec go = () =>
    switch span->RegExp.exec(text) {
    | Some(found) =>
      let start = found->RegExp.Result.index
      let whole = found->RegExp.Result.fullMatch
      out := out.contents ++ change(text->String.slice(~start=at.contents, ~end=start)) ++ whole
      at := start + whole->String.length
      go()
    | None => ()
    }
  go()
  out.contents ++ change(text->String.slice(~start=at.contents))
}

let escape = text => text->outsideCode(part => part->String.replaceRegExp(atomRefs, "$1\\{{"))
let unescape = text => text->outsideCode(part => part->String.replaceRegExp(escapedRefs, "{{"))

let clean = line => line->String.endsWith("\r") ? line->String.slice(~start=0, ~end=-1) : line

type shape =
  | Blank
  | Title
  | Item
  | Fence
  | Colon
  | Comment
  | Formula
  | Bar
  | Plain
  | Indented
  | Unknown

let titleLine = /^#{1,3} +\S/
let colonOpen = /^:{3,}\s*\S/
let colonClose = /^:{3,}\s*$/

let unknowns = [
  /^>/,
  /^\d+[.)](\s|$)/,
  /^[*+](\s|$)/,
  /^#{1,6}(\s|$)/,
  /^=+\s*$/,
  /^([-*_])\s*(\1\s*){2,}$/,
  /^-{2,}\s*$/,
  /^<[A-Za-z\/!?]/,
  /^\[[^\]]+\]:/,
  /^:{3,}\s*$/,
  /^:?-+:?(\s*\|\s*:?-+:?)+\s*\|?\s*$/,
]

let shape = line =>
  if line->String.trim == "" {
    Blank
  } else if RegExp.test(/^\s/, line) {
    Indented
  } else if RegExp.test(titleLine, line) {
    Title
  } else if line->String.startsWith("<!--") {
    Comment
  } else if unknowns->Array.some(rule => RegExp.test(rule, line)) {
    Unknown
  } else if line == "-" || line->String.startsWith("- ") {
    Item
  } else if Code.opens(line)->Option.isSome {
    Fence
  } else if RegExp.test(colonOpen, line) {
    Colon
  } else if line->String.startsWith("$$") {
    Formula
  } else if Table.isRow(line) {
    Bar
  } else {
    Plain
  }

let at = (lines, index) => lines->Array.getUnsafe(index)->clean

let space = /\s+/g
let joined = text => text->String.replaceRegExp(space, " ")->String.trim

/** The first line in the range that passes `test`. */
let firstFrom = (lines, ~from, ~to, test) => {
  let rec go = index =>
    if index >= to {
      None
    } else if test(at(lines, index)) {
      Some(index)
    } else {
      go(index + 1)
    }
  go(from)
}

/** Whether a table's header starts at `index`: a bar line with a delimiter line under it. */
let header = (lines, index, ~to) =>
  index + 1 < to && Table.read(at(lines, index) ++ "\n" ++ at(lines, index + 1))->Option.isSome

/** Whether the line at `index` starts a block, so it ends a paragraph, a list or a table. */
let starts = (lines, index, ~to) =>
  switch shape(at(lines, index)) {
  | Title | Item | Fence | Colon | Comment | Formula => true
  | Bar => header(lines, index, ~to)
  | _ => false
  }

/** The line after a range, with the blank lines at its end left out. */
let trimmed = (lines, ~start, ~end) => {
  let rec go = end => end > start && shape(at(lines, end - 1)) == Blank ? go(end - 1) : end
  go(end)
}

let runEnd = (lines, ~from, ~to) =>
  firstFrom(lines, ~from, ~to, line => shape(line) == Blank)->Option.getOr(to)

/** The line that closes the colon block at `from`. A fence and a nested colon block keep their own closes. */
let colonEnd = (lines, ~from, ~to) => {
  let rec go = (index, depth) =>
    if index >= to {
      None
    } else {
      let line = at(lines, index)
      switch Code.opens(line) {
      | Some((fence, _)) =>
        firstFrom(lines, ~from=index + 1, ~to, Code.closes(_, ~fence))->Option.flatMap(end =>
          go(end + 1, depth)
        )
      | None =>
        if RegExp.test(colonClose, line) {
          depth == 1 ? Some(index) : go(index + 1, depth - 1)
        } else {
          go(index + 1, shape(line) == Colon ? depth + 1 : depth)
        }
      }
    }
  go(from + 1, 1)
}

/** The end of the paragraph at `from`, or nothing when an unknown line is in it. */
let paragraphEnd = (lines, ~from, ~to) => {
  let rec go = index =>
    if index >= to {
      Some(index)
    } else {
      switch shape(at(lines, index)) {
      | Blank => Some(index)
      | Unknown => None
      | _ if starts(lines, index, ~to) => Some(index)
      | _ => go(index + 1)
      }
    }
  go(from + 1)
}

/** The line after the list at `from`. */
let listEnd = (lines, ~from, ~to) => {
  let rec go = index =>
    if index >= to {
      index
    } else {
      switch shape(at(lines, index)) {
      | Blank =>
        switch firstFrom(lines, ~from=index, ~to, line => shape(line) != Blank) {
        | Some(next) if [Item, Indented]->Array.includes(shape(at(lines, next))) => go(next)
        | _ => index
        }
      | Item | Plain | Indented | Unknown => go(index + 1)
      | Bar if !header(lines, index, ~to) => go(index + 1)
      | _ => index
      }
    }
  go(from + 1)
}

let nestedItem = /^\s+([-*+]|\d+[.)])(\s|$)/

/** The items of a list, as ranges and texts, or nothing when the reader does not hold the list. */
let items = (lines, ~from, ~end) => {
  let out = []
  let good = ref(true)
  for index in from to end - 1 {
    let line = at(lines, index)
    switch (shape(line), out->Array.at(-1)) {
    | (Blank, _) => ()
    | (Item, _) => out->Array.push((index, index + 1, line->String.slice(~start=1)))
    | (Plain | Bar | Indented, Some((start, _, text)))
      if !RegExp.test(nestedItem, line) && shape(at(lines, index - 1)) != Blank =>
      out->Array.setUnsafe(out->Array.length - 1, (start, index + 1, text ++ " " ++ line))
    | _ => good := false
    }
  }
  good.contents ? Some(out->Array.map(((start, end, text)) => (start, end, joined(text)))) : None
}

/** The key of a `:::` line: the word after its colons. */
let colonKey = line =>
  /^\s*:{3,}\s*([^\s:]+)/
  ->RegExp.exec(line)
  ->Option.flatMap(found => found->RegExp.Result.matches->Array.getUnsafe(0))

/**
 The blocks of the lines from `from` up to `to`. A `:::` line whose key the
 host declares in `blocks` is a block of the host's format, and one whose
 key is one of its callout `kinds` is a callout. A fence is always code.
*/
let rec cut = (lines, ~from, ~to, ~kinds, ~blocks, ~single=false): array<found> => {
  let out = []
  let push = (start, end, kind, text) => out->Array.push({start, end, kind, text, inside: false})
  let dark = (start, end) => push(start, trimmed(lines, ~start, ~end), Opaque(format), "")
  let rec go = index =>
    if index < to {
      let line = at(lines, index)
      switch shape(line) {
      | Blank => go(index + 1)
      | Title =>
        let (form, text) = Form.read(line)
        push(index, index + 1, Text(form), text->String.trim)
        go(index + 1)
      | Fence =>
        let (fence, _) = Code.opens(line)->Option.getOrThrow
        switch firstFrom(lines, ~from=index + 1, ~to, Code.closes(_, ~fence)) {
        | None =>
          dark(index, to)
          go(to)
        | Some(end) =>
          let own = lines->Array.slice(~start=index, ~end=end + 1)->Array.map(clean)
          switch Code.read(own->Array.join("\n")) {
          | Some((form, _)) => push(index, end + 1, Text(form), "")
          | None => dark(index, end + 1)
          }
          go(end + 1)
        }
      | Colon =>
        switch colonEnd(lines, ~from=index, ~to) {
        | None =>
          dark(index, to)
          go(to)
        | Some(end) =>
          let key = colonKey(line)
          switch key->Option.flatMap(key => blocks->Dict.get(key)) {
          | Some(format) => push(index, end + 1, Opaque(format), "")
          | None =>
            switch key->Option.filter(key => kinds->Array.includes(key))->Option.flatMap(_ =>
              callout(lines, ~start=index, ~end, ~kinds, ~blocks, ~single)
            ) {
            | Some(found) => found->Array.forEach(block => out->Array.push(block))
            | None => dark(index, end + 1)
            }
          }
          go(end + 1)
        }
      | Comment =>
        let end =
          firstFrom(lines, ~from=index, ~to, part => part->String.includes("-->"))->Option.mapOr(
            to,
            end => end + 1,
          )
        dark(index, end)
        go(end)
      | Formula =>
        let end = if line->String.slice(~start=2)->String.includes("$$") {
          index + 1
        } else {
          firstFrom(lines, ~from=index + 1, ~to, part =>
            part->String.trimEnd->String.endsWith("$$")
          )->Option.mapOr(to, end => end + 1)
        }
        dark(index, end)
        go(end)
      | Bar if header(lines, index, ~to) =>
        let rec rows = at_ =>
          at_ < to && shape(at(lines, at_)) == Bar && !header(lines, at_, ~to) ? rows(at_ + 1) : at_
        let end = rows(index + 2)
        let closed = end >= to || shape(at(lines, end)) == Blank || starts(lines, end, ~to)
        if closed {
          let row = at(lines, index) ++ "\n" ++ at(lines, index + 1)
          switch Table.read(row) {
          | Some((form, _)) => push(index, index + 2, Text(form), row)
          | None => ()
          }
          for body in index + 2 to end - 1 {
            push(body, body + 1, Text(Row), at(lines, body))
          }
          go(end)
        } else {
          let end = runEnd(lines, ~from=end, ~to)
          dark(index, end)
          go(end)
        }
      | Item =>
        let end = listEnd(lines, ~from=index, ~to)
        switch items(lines, ~from=index, ~end) {
        | Some(found) =>
          found->Array.forEach(((start, end, text)) => {
            let (form, text) = Form.read("- " ++ text)
            push(start, end, Text(form), text)
          })
        | None => dark(index, end)
        }
        go(end)
      | Plain | Bar =>
        switch single ? Some(index + 1) : paragraphEnd(lines, ~from=index, ~to) {
        | Some(end) =>
          let text = lines->Array.slice(~start=index, ~end)->Array.map(clean)->Array.join(" ")
          push(index, end, Text(Paragraph), joined(text))
          go(end)
        | None =>
          let end = runEnd(lines, ~from=index, ~to)
          dark(index, end)
          go(end)
        }
      | Unknown | Indented =>
        let end = runEnd(lines, ~from=index, ~to)
        dark(index, end)
        go(end)
      }
    }
  go(from)
  out
}
/** The start and the blocks of the callout at `start`, when the reader holds every block in it. */
and callout = (lines, ~start, ~end, ~kinds, ~blocks, ~single) =>
  Callout.read(at(lines, start))->Option.flatMap(_ => {
    let blocks = cut(lines, ~from=start + 1, ~to=end, ~kinds, ~blocks, ~single)
    let held = blocks->Array.every(block =>
      switch block.kind {
      | Text(_) => true
      | _ => false
      }
    )
    if held {
      let last = blocks->Array.at(-1)->Option.mapOr(start + 1, block => block.end)
      let close = lines->Array.slice(~start=last, ~end=end + 1)
      Some([
        {start, end: start + 1, kind: Start({close, upto: end + 1}), text: "", inside: false},
        ...blocks->Array.map(block => {...block, inside: true}),
      ])
    } else {
      None
    }
  })

/** A row in a callout: each of its lines behind `> `, or `>` alone when it is empty. */
let marks = row =>
  row->String.split("\n")->Array.map(line => line == "" ? ">" : "> " ++ line)->Array.join("\n")

/**
 A file's text, read into a section. `kinds` are the host's callouts, and
 `blocks` its own `:::` blocks, by key, with their format. A `:::` block of
 another key is kept as it is written. A fence is always code. With
 `single`, each line of prose is a paragraph of its own, as text pasted from
 another app means it.
*/
let read = (
  text: string,
  ~kinds: array<string>,
  ~blocks as owned: dict<string>,
  ~single=false,
): t => {
  let front = switch RegExp.exec(frontmatter, text) {
  | Some(found) => RegExp.Result.fullMatch(found)
  | None => ""
  }
  let lines = text->String.slice(~start=String.length(front))->String.split("\n")
  let found = cut(lines, ~from=0, ~to=lines->Array.length, ~kinds, ~blocks=owned, ~single)
  let blocks = Dict.make()
  let atoms = []
  let rows = []
  let upto = ref(0)
  // The line after the callout the last block was in, which the next block
  // outside it starts its gap from.
  let closing = ref(None)
  let leave = () => {
    closing.contents->Option.forEach(end => upto := end)
    closing := None
  }
  found->Array.forEachWithIndex(({start, end, kind, text, inside}, index) => {
    if !inside {
      leave()
    }
    let id = `b${Int.toString(index)}`
    let own = lines->Array.slice(~start, ~end)
    let source = own->Array.map(clean)->Array.join("\n")
    blocks->Dict.set(id, {gap: lines->Array.slice(~start=upto.contents, ~end=start), lines: own, kind, inside})
    upto := end
    switch kind {
    | Start({upto: after}) =>
      closing := Some(after)
      rows->Array.push((id, source))
    | Text(form) =>
      let row = switch form {
      | Code(_) => source
      | Table(_) | Row => escape(source)
      | _ => Form.write(form, escape(text))
      }
      rows->Array.push((id, inside ? marks(row) : row))
    | Opaque(format) =>
      let atom = `a${Int.toString(atoms->Array.length + 1)}`
      atoms->Array.push({Section.id: atom, format, value: JSON.String(source), placement: Dict.make()})
      rows->Array.push((id, `:: {{${atom}}}`))
    }
  })
  leave()
  let section: Section.t = {id: "page", blocks: rows, atoms, uses: []}
  let given = Storage.write(Storage.read(section), ~id="page").blocks->Dict.fromArray
  {front, blocks, tail: lines->Array.slice(~start=upto.contents), section, given}
}

// ── Writing back ────────────────────────────────────────────────────────

let words = text =>
  text->String.trim->String.splitByRegExp(/\s+/)->Array.filterMap(word => word)->Array.filter(word => word != "")

/** For each word of `a`, the word of `b` it matches in a longest common subsequence. */
let matched = (a: array<string>, b: array<string>) => {
  let rows = a->Array.length
  let columns = b->Array.length
  let table = Array.fromInitializer(~length=rows + 1, _ => Array.make(~length=columns + 1, 0))
  let cell = (i, j) => table->Array.getUnsafe(i)->Array.getUnsafe(j)
  for i in rows - 1 downto 0 {
    for j in columns - 1 downto 0 {
      table
      ->Array.getUnsafe(i)
      ->Array.setUnsafe(
        j,
        a->Array.getUnsafe(i) == b->Array.getUnsafe(j)
          ? cell(i + 1, j + 1) + 1
          : Math.Int.max(cell(i + 1, j), cell(i, j + 1)),
      )
    }
  }
  let found: array<option<int>> = Array.make(~length=rows, None)
  let i = ref(0)
  let j = ref(0)
  while i.contents < rows && j.contents < columns {
    if a->Array.getUnsafe(i.contents) == b->Array.getUnsafe(j.contents) {
      found->Array.setUnsafe(i.contents, Some(j.contents))
      i := i.contents + 1
      j := j.contents + 1
    } else if cell(i.contents + 1, j.contents) >= cell(i.contents, j.contents + 1) {
      i := i.contents + 1
    } else {
      j := j.contents + 1
    }
  }
  found
}

let capture = (found, index) =>
  found->RegExp.Result.matches->Array.get(index)->Option.flatMap(x => x)->Option.getOr("")

let leadMarked = /^(\s*(?:#{1,3}|-(?:\s+\[[ xX]\](?=\s|$))?)?\s*)(.*)$/
let leadPlain = /^(\s*)(.*)$/

/** A line's start, its indent or its marker, and its words. */
let parts = (line, ~marked) =>
  switch RegExp.exec(marked ? leadMarked : leadPlain, clean(line)) {
  | Some(found) => (capture(found, 0), words(capture(found, 1)))
  | None => ("", words(line))
  }

// A word that would start another block when it starts a line.
let opener = /^([-+*>]|\d+[.)]|#{1,6}|:{3,}|`{3,}|~{3,}|=+)$/

/** The edited text, broken into lines after the same words as `before`. */
let rebroken = (before: array<string>, text: string, ~form: Doc.form) => {
  let lines = before->Array.mapWithIndex((line, i) => parts(line, ~marked=i == 0 && form != Paragraph))
  let old = lines->Array.flatMap(Pair.second)
  let fresh = words(text)
  let found = matched(old, fresh)
  // The new word each line but the last ends after.
  let breaks = []
  let seen = ref(0)
  lines->Array.forEachWithIndex(((_, own), i) => {
    let first = seen.contents
    seen := first + own->Array.length
    if i < lines->Array.length - 1 {
      let rec back = k =>
        if k < first {
          None
        } else {
          switch found->Array.getUnsafe(k) {
          | Some(j) => Some(j)
          | None => back(k - 1)
          }
        }
      switch back(seen.contents - 1) {
      | Some(j)
        if j < fresh->Array.length - 1 &&
        breaks->Array.at(-1)->Option.mapOr(true, ((last, _)) => j > last) &&
        !RegExp.test(opener, fresh->Array.getUnsafe(j + 1)) =>
        breaks->Array.push((j, i + 1))
      | _ => ()
      }
    }
  })
  let out = []
  let from = ref(0)
  let starts = [(-1, 0), ...breaks]
  starts->Array.forEachWithIndex(((_, line), k) => {
    let upto = switch starts->Array.get(k + 1) {
    | Some((next, _)) => next + 1
    | None => fresh->Array.length
    }
    let start = Pair.first(lines->Array.getUnsafe(line))
    out->Array.push(start ++ fresh->Array.slice(~start=from.contents, ~end=upto)->Array.join(" "))
    from := upto
  })
  out
}

let display = /^:: \{\{([^{}]+)\}\}$/

/** The text of a block the editor wrote, as the lines of the file. */
let fresh = (form: Doc.form, text) => [Form.lead(form) ++ unescape(text)]

let isStart = (form: Doc.form) =>
  switch form {
  | Callout(_) => true
  | _ => false
  }

/** The lines of a block whose row is its lines: nothing rebreaks them. */
let plainLines = (form: Doc.form, row: string) =>
  switch form {
  | Callout(_) | Code(_) => Some(row->String.split("\n"))
  | Table(_) | Row => Some(unescape(row)->String.split("\n"))
  | _ => None
  }

/** The file's text, from the section the editor holds. */
let write = (page: t, section: Section.t): string => {
  let doc = Storage.read(section)
  let sources = section.atoms->Array.map(atom => (atom.id, atom.value))->Dict.fromArray
  let out = []
  let push = lines => lines->Array.forEach(line => out->Array.push(line))
  let previous = ref(None)
  // The lines that close the callout the last block is in, when it is in one.
  let open_ = ref(None)
  // Whether the last block is a callout's start.
  let started = ref(false)
  let close = () =>
    open_.contents->Option.forEach(lines => {
      push(lines)
      open_ := None
      previous := Some(Doc.Display)
    })
  section.blocks->Array.forEachWithIndex(((id, row), index) => {
    let form = (doc.blocks->Array.getUnsafe(index)).form
    let inside = (doc.blocks->Array.getUnsafe(index)).inCallout == Some(true)
    let start = isStart(form)
    if start || !inside {
      close()
    }
    let first = started.contents
    let own = inside ? Storage.inside(row)->Option.getOr(row) : row
    let text = Form.read(own)->Pair.second
    let atom = start ? None : RegExp.exec(display, own)->Option.map(found => capture(found, 0))
    let kept = page.blocks->Dict.get(id)
    // The gap of a block that is new, or that moved into a callout or out of one.
    let made = () =>
      switch (previous.contents, form) {
      | _ if first => []
      | (None, _) => []
      | (Some(was), form) if Doc.isListed(was) && Doc.isListed(form) => []
      | (Some(Table(_) | Row), Row) => []
      | _ => [""]
      }
    let gap = switch kept {
    | _ if first && inside => kept->Option.mapOr([], kept => kept.inside ? kept.gap : [])
    | Some(kept) if kept.inside == inside => kept.gap
    | _ => made()
    }
    let lines = switch (kept, atom) {
    | (_, Some(atom)) =>
      let source = sources->Dict.get(atom)->Option.flatMap(JSON.Decode.string)->Option.getOr("")
      switch kept {
      | Some(kept) if kept.lines->Array.map(clean)->Array.join("\n") == source => kept.lines
      | _ => source->String.split("\n")
      }
    | (Some(kept), None) =>
      switch (kept.kind, plainLines(form, own)) {
      | _ if page.given->Dict.get(id) == Some(row) => kept.lines
      | (_, Some(lines)) => lines
      | (Text(was), None) if was == form => rebroken(kept.lines, unescape(text), ~form)
      | _ => fresh(form, text)
      }
    | (None, None) => plainLines(form, own)->Option.getOr(fresh(form, text))
    }
    let gap = out->Array.length == 0 && kept->Option.isNone ? [] : gap
    push(gap)
    push(lines)
    previous := Some(atom->Option.isSome ? Doc.Display : form)
    started := start
    if start {
      open_ :=
        Some(
          switch kept {
          | Some({kind: Start({close})}) => close
          | _ => [":::"]
          },
        )
    }
  })
  close()
  push(page.tail)
  page.front ++ out->Array.join("\n")
}
