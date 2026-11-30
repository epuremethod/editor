// A markdown file as one section, and the section written back as the file.
//
// The reader gives each line a shape and knows a short list of shapes. It
// does not apply all the CommonMark block rules: lines of a shape it does not
// know stay opaque, an atom that holds their exact source. Each block keeps
// its lines, so a block that nobody edited writes back with the same bytes.

/** The format of an atom that holds lines the reader does not know. */
let format = "markdown"

/** The format of an atom that holds an image on a line of its own, written as its line. The host draws it. */
let imageFormat = "image"

/** A line that holds only an image: its text, its source, and a title in quotes. */
let image = /^!\[[^\]\n]*\]\([^\s()]*(?:\s+"[^"\n]*")?\)\s*$/

/** The forms an atom has in a file: the formats the host names for `{{format value}}`, its notations, and the ids of the atoms that stay references. */
type rules = {formats: array<string>, notations: array<Blocks.notation>, ids: array<string>}

/** An inline atom as a file spells it. */
type spelt = {format: string, value: string, source: string}

type kind =
  | Text(Doc.form)
  | Opaque(string)
  /** A block in a block notation. */
  | Noted({format: string, value: string})
  /** A callout's start line. `close` is the lines after its last block, its `:::` included, and `upto` the line after them. */
  | Start({close: array<string>, upto: int})

/**
 A block of the file: the blank lines before it that are no block of their
 own, its own lines, and whether it is in a callout. `refs` are its lines
 with a mark in place of each inline atom, and `atoms` the ids of those
 atoms. An empty paragraph holds one blank line as its line.
*/
type kept = {
  gap: array<string>,
  lines: array<string>,
  kind: kind,
  inside: bool,
  refs: array<string>,
  atoms: array<string>,
}

/** A block found in the file, as a range of its lines. */
type found = {start: int, end: int, kind: kind, text: string, inside: bool}

type t = {
  /** The frontmatter, with its fences and the line break after them. */
  front: string,
  blocks: dict<kept>,
  /** The blank lines after the last block that are no block of their own. */
  tail: array<string>,
  section: Section.t,
  /** Each block's row as the editor writes it when nobody changed it. */
  given: dict<string>,
  rules: rules,
  /** Each inline atom as the file spells it, by id. */
  spelt: dict<spelt>,
}

let frontmatter = /^---\r?\n[\s\S]*?\r?\n---[ \t]*(\r?\n|$)/

type step =
  /** This text in place of the characters up to the index. */
  | Put(string, int)
  /** This many characters, as they are. */
  | Keep(int)
  | Halt

/**
 The text outside code, with the step that `read` gives at each index. A
 code span keeps its text, by the rule of `Inline`. A backslash keeps the
 character after it as text, unless `escaped` gives another step for the
 index of the backslash. A `Halt` ends the walk, which gives its index
 beside the text before it.
*/
let outside = (text: string, ~escaped: int => step=_ => Keep(2), read: int => step) => {
  let length = text->String.length
  let out = ref("")
  let rec go = index =>
    if index >= length {
      None
    } else {
      let step = switch text->String.charAt(index) {
      | "\\" => escaped(index)
      | "`" => Keep(Inline.codeEnd(text, index) - index)
      | _ => read(index)
      }
      switch step {
      | Put(part, after) =>
        out := out.contents ++ part
        go(after)
      | Keep(size) =>
        out := out.contents ++ text->String.slice(~start=index, ~end=index + size)
        go(index + size)
      | Halt => Some(index)
      }
    }
  let halt = go(0)
  (out.contents, halt)
}

// The editor reads double braces as one of its references. In a file they
// are text.
let escape = text =>
  outside(text, index =>
    text->String.startsWithFrom("{{", index) ? Put("\\{{", index + 2) : Keep(1)
  )->Pair.first

let clean = line => line->String.endsWith("\r") ? line->String.slice(~start=0, ~end=-1) : line

// ── Atoms in a line ─────────────────────────────────────────────────────

// An inline atom stands in a line as a name between two private characters,
// which no file holds, while the reader cuts the lines into blocks.
let markOpen = "\u{E000}"
let markClose = "\u{E001}"
let mark = name => markOpen ++ name ++ markClose

/** The text with each mark replaced by what `change` gives for its name. */
let swap = (text: string, change: string => string) =>
  text
  ->String.split(markOpen)
  ->Array.mapWithIndex((part, index) =>
    switch (index, part->String.indexOf(markClose)) {
    | (0, _) | (_, -1) => part
    | (_, close) =>
      change(part->String.slice(~start=0, ~end=close)) ++ part->String.slice(~start=close + 1)
    }
  )
  ->Array.join("")

/** The names of the marks in a text, in order. */
let marks = (text: string) => {
  let out = []
  swap(text, name => {
    out->Array.push(name)
    ""
  })->ignore
  out
}

let blank = /^\s$/
let isSpace = (text, index) => RegExp.test(blank, text->String.charAt(index))

type start =
  /** An atom, the index after it, and the length of its start. */
  | Atom(spelt, int, int)
  /** A reference to an atom that stays one, and the index after it. */
  | Ref(string, int)
  /** A start in braces of this length, with no close in the text. */
  | Open(int)
  /** A start of this length that is text. */
  | Skip(int)
  | No

/**
 The atom in braces whose `{{format` ends at `after`. The close is the end
 of the first run of closing braces, looked for from `from` when the lines
 before it are known to hold none.
*/
let braced = (text, ~at, ~after, ~format, ~from=0) => {
  let length = text->String.length
  let body = if text->String.startsWithFrom("}}", after) {
    after
  } else if text->String.startsWithFrom("\r\n", after) {
    after + 2
  } else {
    after + 1
  }
  switch text->String.indexOfFrom("}}", Math.Int.max(body, from)) {
  | -1 => Open(after - at)
  | close =>
    let rec last = index =>
      index + 2 < length && text->String.charAt(index + 2) == "}" ? last(index + 1) : index
    let close = last(close)
    Atom(
      {
        format,
        value: text->String.slice(~start=body, ~end=close),
        source: text->String.slice(~start=at, ~end=close + 2),
      },
      close + 2,
      after - at,
    )
  }
}

/** The atom a notation spells from `at`: tight, on one line, up to its first end with no backslash before it. */
let spelled = (text, ~at, notation: Blocks.notation) => {
  let size = notation.start->String.length
  let body = at + size
  let length = text->String.length
  let rec close = index =>
    if index >= length || text->String.charAt(index) == "\n" {
      None
    } else if text->String.charAt(index) == "\\" {
      close(index + 2)
    } else if text->String.startsWithFrom(notation.end, index) {
      Some(index)
    } else {
      close(index + 1)
    }
  switch body < length && !isSpace(text, body) ? close(body) : None {
  | Some(end) if end > body && !isSpace(text, end - 1) =>
    let after = end + notation.end->String.length
    Atom(
      {
        format: notation.format,
        value: text->String.slice(~start=body, ~end),
        source: text->String.slice(~start=at, ~end=after),
      },
      after,
      size,
    )
  | _ => Skip(size)
  }
}

/** What starts at `at`. The longest start wins, and a start with no end is text. */
let starting = (text: string, at: int, rules: rules, ~from=0): start => {
  let best = ref((0, () => No))
  let offer = (size, read) =>
    if size > Pair.first(best.contents) {
      best := (size, read)
    }
  if text->String.startsWithFrom("{{", at) {
    rules.ids->Array.forEach(id => {
      let word = "{{" ++ id ++ "}}"
      if text->String.startsWithFrom(word, at) {
        let size = word->String.length
        offer(size, () => Ref(id, at + size))
      }
    })
    rules.formats->Array.forEach(format => {
      let after = at + 2 + format->String.length
      if (
        text->String.startsWithFrom(format, at + 2) &&
          (text->String.startsWithFrom("}}", after) ||
            (after >= text->String.length ||
            isSpace(text, after)))
      ) {
        offer(after - at, () => braced(text, ~at, ~after, ~format, ~from))
      }
    })
  }
  rules.notations->Array.forEach(notation =>
    if text->String.startsWithFrom(notation.start, at) {
      let size = notation.start->String.length
      offer(size, () => notation.block == Some(true) ? Skip(size) : spelled(text, ~at, notation))
    }
  )
  Pair.second(best.contents)()
}

/**
 The step for a start that a row holds as text. It takes a backslash when
 the reader would take it as an atom, a reference or open braces.
*/
let guarded = (text: string, index: int, rules: rules) =>
  switch starting(text, index, rules) {
  | Atom(_, _, size) | Open(size) =>
    Put("\\" ++ text->String.slice(~start=index, ~end=index + size), index + size)
  | Ref(id, after) => Put("\\{{" ++ id ++ "}}", after)
  | Skip(size) => Keep(size)
  | No => Keep(1)
  }

/** The atom that a text spells from its first character to its last. */
let whole = (text: string, rules: rules) =>
  switch starting(text, 0, rules) {
  | Atom(found, after, _) if after == text->String.length => Some(found)
  | _ => None
  }

/** An inline atom as the file spells it: its first notation that reads back as the atom, or its braces. */
let inline = (~format, ~value, rules: rules) => {
  let braces =
    "{{" ++
    format ++
    (value == "" ? "" : (value->String.includes("\n") ? "\n" : " ") ++ value) ++ "}}"
  rules.notations
  ->Array.filter(notation => notation.format == format && notation.block != Some(true))
  ->Array.map(notation => notation.start ++ value ++ notation.end)
  ->Array.find(source =>
    switch whole(source, rules) {
    | Some(found) => found.format == format && found.value == value
    | None => false
    }
  )
  ->Option.getOr(braces)
}

type shape =
  | Blank
  | Title
  | Item
  | Numbered
  | Fence
  | Colon
  | Comment
  | Formula
  | Bar
  | Rule
  | Footnote
  | Plain
  | Indented
  | Unknown

let titleLine = /^#{1,3} +\S/
let colonOpen = /^:{3,}\s*\S/
let colonClose = /^:{3,}\s*$/
let ruleLine = /^(?:-{3,}|\*{3,}|_{3,})\s*$/
let numberLine = /^\d{1,9}\.(\s|$)/

// A numbered item interrupts a paragraph only when it starts at one and
// holds text, as CommonMark reads it. Under a paragraph, another number is
// text of the paragraph.
let interrupts = line => RegExp.test(/^1\.\s+\S/, line)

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
  } else if RegExp.test(ruleLine, line) {
    Rule
  } else if RegExp.test(numberLine, line) {
    Numbered
  } else if RegExp.test(Form.footnote, line) {
    Footnote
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

let spaced = / {2,}$/

/**
 A line of a paragraph or an item without its hard break, and whether it
 ends in one: a backslash that no backslash escapes, or two spaces or more.
*/
let hardEnd = line =>
  if Inline.breaks(line) {
    (line->String.slice(~start=0, ~end=-1), true)
  } else {
    (line, RegExp.test(spaced, line))
  }

/**
 The lines of a paragraph or an item as one text. A hard break at the end of
 a line is a new line, and any other line end is a space. A backslash at
 the end of the last line is text, as CommonMark reads it.
*/
let lined = (lines: array<string>) => {
  let last = lines->Array.length - 1
  lines->Array.reduceWithIndex("", (out, line, index) => {
    let (line, hard) = index < last ? hardEnd(line) : (line, false)
    out ++ joined(line) ++ (index == last ? "" : hard ? "\n" : " ")
  })
}

/** The first line in the range that passes `test`. With `fenced`, a fence keeps its lines from the test. */
let rec firstFrom = (lines, ~from, ~to, ~fenced=false, test) => {
  let rec go = index =>
    if index >= to {
      None
    } else {
      switch fenced ? fenceEnd(lines, index, ~to) : None {
      | Some(end) => end->Option.flatMap(end => go(end + 1))
      | None => test(at(lines, index)) ? Some(index) : go(index + 1)
      }
    }
  go(from)
}
/** When a fence opens at `index`, the line that closes it, if any. */
and fenceEnd = (lines, index, ~to) =>
  Code.opens(at(lines, index))->Option.map(((fence, _)) =>
    firstFrom(lines, ~from=index + 1, ~to, Code.closes(_, ~fence))
  )

/** Whether a table's header starts at `index`: a bar line with a delimiter line under it. */
let header = (lines, index, ~to) =>
  index + 1 < to && Table.read(at(lines, index) ++ "\n" ++ at(lines, index + 1))->Option.isSome

/** Whether the line at `index` starts a block, so it ends a paragraph, a list or a table. */
let starts = (lines, index, ~to) =>
  switch shape(at(lines, index)) {
  | Title | Item | Fence | Colon | Comment | Formula | Rule => true
  | Numbered => interrupts(at(lines, index))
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

/**
 The block notation that starts at `index`, with the line that closes it and
 the value between. The longest start wins. The end closes its own line or
 a line under it.
*/
let noted = (lines, index, ~to, notations: array<Blocks.notation>) => {
  let line = at(lines, index)
  notations
  ->Array.filter(notation =>
    notation.block == Some(true) && line->String.startsWith(notation.start)
  )
  ->Array.reduce(None, (best: option<Blocks.notation>, notation) =>
    switch best {
    | Some(best) if best.start->String.length >= notation.start->String.length => Some(best)
    | _ => Some(notation)
    }
  )
  ->Option.flatMap(notation => {
    let closes = part => part->String.trimEnd->String.endsWith(notation.end)
    let own =
      line->String.trimEnd->String.length >=
        notation.start->String.length + notation.end->String.length
    let end = own && closes(line) ? Some(index) : firstFrom(lines, ~from=index + 1, ~to, closes)
    end->Option.map(end => {
      let source =
        lines
        ->Array.slice(~start=index, ~end=end + 1)
        ->Array.map(clean)
        ->Array.join("\n")
        ->String.trimEnd
      let value =
        source
        ->String.slice(
          ~start=notation.start->String.length,
          ~end=source->String.length - notation.end->String.length,
        )
        ->String.trim
      (notation.format, value, end)
    })
  })
}

type marked = {
  /** The lines, with a mark in place of each inline atom. An atom of several lines makes one line. */
  lines: array<string>,
  /** For each of those lines, the line of the file it starts at. */
  first: array<int>,
  found: array<start>,
}

/**
 The lines of a file with its inline atoms marked. A fence and a block
 notation keep their lines. Each other run of lines with no empty line is
 read as one text. Braces that the run leaves open take the lines down to
 the one that closes them, empty lines included.
*/
let marking = (source: array<string>, rules: rules): marked => {
  let total = source->Array.length
  let lines = []
  let first = []
  let found = []
  let keep = (from, to) =>
    for index in from to to - 1 {
      lines->Array.push(source->Array.getUnsafe(index))
      first->Array.push(index)
    }
  let block = index =>
    switch fenceEnd(source, index, ~to=total) {
    | Some(end) => Some(end->Option.mapOr(total, end => end + 1))
    | None => noted(source, index, ~to=total, rules.notations)->Option.map(((_, _, end)) => end + 1)
    }
  let rec go = index =>
    if index < total {
      switch block(index) {
      | Some(end) =>
        keep(index, end)
        go(end)
      | None if shape(at(source, index)) == Blank =>
        keep(index, index + 1)
        go(index + 1)
      | None =>
        let rec run = end =>
          end < total && shape(at(source, end)) != Blank && block(end)->Option.isNone
            ? run(end + 1)
            : end
        let before = found->Array.length
        let name = hit => {
          found->Array.push(hit)
          mark(Int.toString(found->Array.length - 1))
        }
        // Braces with no close in the text are text, unless `stop` says that
        // lines under the text close them: the walk then ends at the braces.
        let scanned = (text, ~stop) =>
          outside(text, index =>
            switch starting(text, index, rules) {
            | Atom(atom, after, _) => Put(name(Atom(atom, 0, 0)), after)
            | Ref(id, after) => Put(name(Ref(id, 0)), after)
            | Open(_) if stop() => Halt
            | Open(size) | Skip(size) => Keep(size)
            | No => Keep(1)
            }
          )
        // The text from `line` on, where `head` is what is left of that line.
        // Braces that stay open at the end of its run take the lines down to
        // the one that closes them, and the text goes on after the close.
        let rec flow = (line, head, done) => {
          let end = run(line + 1)
          let under = source->Array.slice(~start=line + 1, ~end)->Array.map(clean)
          let text = [head, ...under]->Array.join("\n")
          let close = ref(None)
          let stop = () => {
            close :=
              firstFrom(source, ~from=end, ~to=total, ~fenced=true, part =>
                part->String.includes("}}")
              )
            close.contents->Option.isSome
          }
          switch (scanned(text, ~stop), close.contents) {
          | ((marked, Some(open_)), Some(last)) =>
            let held = source->Array.slice(~start=end, ~end=last + 1)->Array.map(clean)
            let whole = [text->String.slice(~start=open_), ...held]->Array.join("\n")
            let from = whole->String.length - at(source, last)->String.length
            switch starting(whole, 0, rules, ~from) {
            | Atom(atom, after, _) =>
              flow(
                last,
                whole->String.slice(~start=after),
                done ++ marked ++ name(Atom(atom, 0, 0)),
              )
            | _ => (done ++ marked ++ whole, last + 1)
            }
          | ((marked, _), _) => (done ++ marked, end)
          }
        }
        let (text, end) = flow(index, at(source, index), "")
        if found->Array.length == before {
          keep(index, end)
        } else {
          let from = ref(index)
          text
          ->String.split("\n")
          ->Array.forEach(line => {
            let held = marks(line)->Array.reduce(0, (sum, name) =>
              switch found->Array.get(Int.fromString(name)->Option.getOr(-1)) {
              | Some(Atom({source}, _, _)) => sum + source->String.split("\n")->Array.length - 1
              | _ => sum
              }
            )
            let last = from.contents + held
            lines->Array.push(
              source->Array.getUnsafe(last)->String.endsWith("\r") ? line ++ "\r" : line,
            )
            first->Array.push(from.contents)
            from := last + 1
          })
        }
        go(end)
      }
    }
  if rules.formats->Array.length + rules.notations->Array.length + rules.ids->Array.length > 0 {
    go(0)
  } else {
    keep(0, total)
  }
  {lines, first, found}
}

/** The line that closes the colon block at `from`. A fence and a nested colon block keep their own closes. */
let colonEnd = (lines, ~from, ~to) => {
  let depth = ref(1)
  firstFrom(lines, ~from=from + 1, ~to, ~fenced=true, line =>
    if RegExp.test(colonClose, line) {
      depth := depth.contents - 1
      depth.contents == 0
    } else {
      if shape(line) == Colon {
        depth := depth.contents + 1
      }
      false
    }
  )
}

/** The end of the paragraph at `from`, or nothing when an unknown line is in it. */
let paragraphEnd = (lines, ~from, ~to) => {
  let rec go = index =>
    if index >= to {
      Some(index)
    } else {
      switch shape(at(lines, index)) {
      | Blank => Some(index)
      // A definition directly under a line of a paragraph is not read.
      | Unknown | Footnote => None
      // Dashes under a line of a paragraph make it a heading, which the
      // reader does not know.
      | Rule if at(lines, index)->String.startsWith("-") => None
      | _ if starts(lines, index, ~to) => Some(index)
      | _ => go(index + 1)
      }
    }
  go(from + 1)
}

/**
 The end of a paragraph of a paste at `from`: each line of prose is a
 paragraph of its own, unless it ends in a hard break, and then the next
 line of prose goes on in it.
*/
let pastedEnd = (lines, ~from, ~to) => {
  let rec go = index =>
    if (
      index < to &&
      Pair.second(hardEnd(at(lines, index - 1))) &&
      [Plain, Bar, Indented]->Array.includes(shape(at(lines, index))) &&
      !starts(lines, index, ~to)
    ) {
      go(index + 1)
    } else {
      index
    }
  go(from + 1)
}

/**
 The line after the footnote's definition at `from`, and whether the reader
 holds it. Its text goes on in the indented lines under it, and a blank line
 or another definition ends it. A line of text directly under it, or a blank
 line then an indented line, which holds a second paragraph, makes the run
 opaque.
*/
let footnoteEnd = (lines, ~from, ~to) => {
  let rec go = (index, held) =>
    if index >= to {
      (index, held)
    } else {
      switch shape(at(lines, index)) {
      | Indented => go(index + 1, held)
      | Footnote => (index, held)
      | Blank =>
        switch firstFrom(lines, ~from=index, ~to, line => shape(line) != Blank) {
        | Some(next) if shape(at(lines, next)) == Indented => go(next, false)
        | _ => (index, held)
        }
      | _ if starts(lines, index, ~to) => (index, held)
      | _ => go(runEnd(lines, ~from=index, ~to), false)
      }
    }
  go(from + 1, true)
}

/** Whether a line of the list of `item` goes on the text of the item above it: a number that does not interrupt it, under a dash. */
let lazy_ = (line, ~item) => item == Item && shape(line) == Numbered && !interrupts(line)

/** The line after the list at `from`, whose items are of the shape `item`: dashes or numbers. */
let listEnd = (lines, ~from, ~to, ~item) => {
  let rec go = index =>
    if index >= to {
      index
    } else {
      let line = at(lines, index)
      switch shape(line) {
      | Blank =>
        switch firstFrom(lines, ~from=index, ~to, line => shape(line) != Blank) {
        | Some(next) if [item, Indented]->Array.includes(shape(at(lines, next))) => go(next)
        | _ => index
        }
      | Plain | Indented | Unknown | Footnote => go(index + 1)
      | found if found == item || lazy_(line, ~item) => go(index + 1)
      | Bar if !header(lines, index, ~to) => go(index + 1)
      | _ => index
      }
    }
  go(from + 1)
}

let nestedItem = /^\s+([-*+]|\d+[.)])(\s|$)/

/** The marker of an item: its dash, or its number and its dot. */
let itemMarker = /^(?:-|\d{1,9}\.)/

/**
 The items of a list whose items are of the shape `item`, as ranges, the
 markers that start them and their texts, or nothing when the reader does
 not hold the list.
*/
let items = (lines, ~from, ~end, ~item) => {
  let out = []
  let good = ref(true)
  for index in from to end - 1 {
    let line = at(lines, index)
    switch (shape(line), out->Array.at(-1)) {
    | (Blank, _) => ()
    | (found, _) if found == item =>
      let marker = RegExp.exec(itemMarker, line)->Option.mapOr("", RegExp.Result.fullMatch)
      out->Array.push((
        index,
        index + 1,
        marker,
        [line->String.slice(~start=marker->String.length)],
      ))
    | (Plain | Bar | Indented | Numbered, Some((start, _, marker, text)))
      if (shape(line) != Numbered || lazy_(line, ~item)) &&
      !RegExp.test(nestedItem, line) &&
      shape(at(lines, index - 1)) != Blank =>
      out->Array.setUnsafe(out->Array.length - 1, (start, index + 1, marker, [...text, line]))
    | _ => good := false
    }
  }
  good.contents
    ? Some(
        out->Array.map(((start, end, marker, text)) => (start, end, marker ++ " " ++ lined(text))),
      )
    : None
}

let starItem = /^\*( |$)/
let starRule = /^\*\s*(\*\s*){2,}$/
let starred = line => RegExp.test(starItem, line) && !RegExp.test(starRule, line)

// In a paste, a star marks an item as a dash does. A file keeps a list
// written with stars as it is, so a save does not change its spelling.
let dashes = (lines, ~from, ~to) => {
  let rec go = index =>
    if index < to {
      let line = at(lines, index)
      if starred(line) {
        lines->Array.setUnsafe(index, "-" ++ line->String.slice(~start=1))
        go(index + 1)
      } else {
        switch shape(line) {
        | Blank | Item | Plain | Indented | Bar => go(index + 1)
        | _ => ()
        }
      }
    }
  go(from)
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
let rec cut = (lines, ~from, ~to, ~kinds, ~blocks, ~notations, ~single=false): array<found> => {
  let out = []
  let push = (start, end, kind, text) => out->Array.push({start, end, kind, text, inside: false})
  let dark = (start, end) => push(start, trimmed(lines, ~start, ~end), Opaque(format), "")
  let rec go = index =>
    if index < to {
      let line = at(lines, index)
      switch (noted(lines, index, ~to, notations), shape(line)) {
      | (Some((format, value, end)), _) =>
        push(index, end + 1, Noted({format, value}), "")
        go(end + 1)
      | (None, found) => plain(index, line, found)
      }
    }
  and plain = (index, line, found) => {
    switch found {
    | Blank => go(index + 1)
    | Title =>
      let (form, text) = Form.read(line)
      push(index, index + 1, Text(form), text->String.trim)
      go(index + 1)
    | Fence =>
      switch fenceEnd(lines, index, ~to)->Option.flatMap(end => end) {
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
          switch key
          ->Option.filter(key => kinds->Array.includes(key))
          ->Option.flatMap(_ =>
            callout(lines, ~start=index, ~end, ~kinds, ~blocks, ~notations, ~single)
          ) {
          | Some(found) => found->Array.forEach(block => out->Array.push(block))
          | None => dark(index, end + 1)
          }
        }
        go(end + 1)
      }
    | Rule =>
      push(index, index + 1, Text(Rule), "")
      go(index + 1)
    | Footnote =>
      let (end, held) = footnoteEnd(lines, ~from=index, ~to)
      if held {
        let (form, text) = Form.read(line)
        let rest = lines->Array.slice(~start=index + 1, ~end)->Array.map(clean)
        push(index, end, Text(form), joined([text, ...rest]->Array.join(" ")))
      } else {
        dark(index, end)
      }
      go(end)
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
    | (Item | Numbered) as item =>
      if single && item == Item {
        dashes(lines, ~from=index, ~to)
      }
      let end = listEnd(lines, ~from=index, ~to, ~item)
      switch items(lines, ~from=index, ~end, ~item) {
      | Some(found) =>
        found->Array.forEach(((start, end, line)) => {
          let (form, text) = Form.read(line)
          push(start, end, Text(form), text)
        })
      | None => dark(index, end)
      }
      go(end)
    | Plain | Bar =>
      let end = single
        ? Some(pastedEnd(lines, ~from=index, ~to))
        : paragraphEnd(lines, ~from=index, ~to)
      switch end {
      // A paragraph of one line that holds only an image.
      | Some(end) if end == index + 1 && RegExp.test(image, clean(line)) =>
        push(index, end, Opaque(imageFormat), "")
        go(end)
      | Some(end) =>
        let text = lines->Array.slice(~start=index, ~end)->Array.map(clean)
        push(index, end, Text(Paragraph), lined(text))
        go(end)
      | None =>
        let end = runEnd(lines, ~from=index, ~to)
        dark(index, end)
        go(end)
      }
    // In a paste, one to three spaces before a line are no indent: the line
    // reads as the shape after them. A file keeps them, as the source of an
    // atom.
    | Indented if single && RegExp.test(/^ {1,3}\S/, line) =>
      let line = line->String.trimStart
      lines->Array.setUnsafe(index, line)
      plain(index, line, shape(line))
    | Unknown if single && starred(line) =>
      dashes(lines, ~from=index, ~to)
      go(index)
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
and callout = (lines, ~start, ~end, ~kinds, ~blocks, ~notations, ~single) =>
  Callout.read(at(lines, start))->Option.flatMap(_ => {
    let blocks = cut(lines, ~from=start + 1, ~to=end, ~kinds, ~blocks, ~notations, ~single)
    let held = blocks->Array.every(block =>
      switch block.kind {
      | Text(_) => true
      | _ => false
      }
    )
    if held {
      let last = blocks->Array.at(-1)->Option.mapOr(start + 1, block => block.end)
      let close = lines->Array.slice(~start=last, ~end=end + 1)
      Some(
        [
          {start, end: start + 1, kind: Start({close, upto: end + 1}), text: "", inside: false},
          ...blocks->Array.map(block => {...block, inside: true}),
        ],
      )
    } else {
      None
    }
  })

/** The forms of an atom that the merged blocks name, with the ids of the atoms that stay references. */
let rulesOf = (merged: Blocks.t, ~ids) => {
  formats: merged.formats->Option.getOr([]),
  notations: merged.notations
  ->Option.getOr([])
  ->Array.filter(notation => notation.start != "" && notation.end != ""),
  ids,
}

/**
 A file's text, read into a section, with the host's `blocks` merged. Their
 kinds make callouts, and their `:::` blocks atoms of their format. A `:::`
 block of another name is kept as it is written. A fence is always code.
 With `single`, each line of prose is a paragraph of its own, as text pasted
 from another app means it, and a blank line is no block. A line that ends
 in a hard break goes on in the next line.

 `{{format value}}` in a line is an inline atom of one of the blocks'
 formats, and their notations are its shorter spellings. The section holds
 a reference in place of each atom, and the atom beside its blocks.

 `mint` gives each new block and atom its id. With `base`, the section the
 file was written from, a block that stays keeps its id, and so does an atom
 whose format and value stay. A reference to an atom of the base stays one.
*/
let read = (
  text: string,
  ~blocks: array<Blocks.t>=[],
  ~single=false,
  ~base: option<Section.t>=?,
  ~mint: option<unit => Doc.id>=?,
): t => {
  let merged = Blocks.merge(blocks)
  let kinds = merged.kinds->Option.getOr([])->Array.map(kind => kind.name)
  let owned = merged.colons->Option.getOr(Dict.make())
  let rules = rulesOf(
    merged,
    ~ids=base->Option.mapOr([], base => base.atoms->Array.map(atom => atom.id)),
  )
  let front = switch RegExp.exec(frontmatter, text) {
  | Some(found) => RegExp.Result.fullMatch(found)
  | None => ""
  }
  let source = text->String.slice(~start=String.length(front))->String.split("\n")
  let {lines, first, found: hits} = marking(source, rules)
  let origin = index => first->Array.get(index)->Option.getOr(source->Array.length)
  let found = cut(
    lines,
    ~from=0,
    ~to=lines->Array.length,
    ~kinds,
    ~blocks=owned,
    ~notations=rules.notations,
    ~single,
  )
  let taken = Set.make()
  base->Option.forEach(base => {
    base.blocks->Array.forEach(((id, _)) => taken->Set.add(id))
    base.atoms->Array.forEach(atom => taken->Set.add(atom.id))
  })
  let counter = (prefix, from) => {
    let next = ref(from)
    let rec free = () => {
      let id = prefix ++ Int.toString(next.contents)
      next := next.contents + 1
      taken->Set.has(id) ? free() : id
    }
    free
  }
  let mintBlock = mint->Option.getOr(counter("b", 0))
  let mintAtom = mint->Option.getOr(counter("a", 1))
  let atoms: array<Section.atom> = []
  let spelt = Dict.make()
  let left = base->Option.mapOr([], base => base.atoms->Array.map(atom => Some(atom)))
  let hold = (atom: Section.atom) => {
    if !(atoms->Array.some(held => held.id == atom.id)) {
      atoms->Array.push(atom)
    }
    atom.id
  }
  let add = (format, value: string) => {
    let same = (slot: option<Section.atom>) =>
      switch slot {
      | Some(atom) => atom.format == format && atom.value == JSON.String(value)
      | None => false
      }
    switch left->Array.findIndex(same) {
    | -1 => hold({id: mintAtom(), format, value: JSON.String(value), placement: Dict.make()})
    | index =>
      let atom = left->Array.getUnsafe(index)->Option.getOrThrow
      left->Array.setUnsafe(index, None)
      hold(atom)
    }
  }
  let named = Dict.make()
  // The id of a marked atom, given at its first reading.
  let idOf = name =>
    switch named->Dict.get(name) {
    | Some(id) => id
    | None =>
      let id = switch hits->Array.get(Int.fromString(name)->Option.getOr(-1)) {
      | Some(Atom(found, _, _)) =>
        let id = add(found.format, found.value)
        spelt->Dict.set(id, found)
        id
      | Some(Ref(id, _)) =>
        left->Array.forEachWithIndex((slot, index) =>
          switch slot {
          | Some(atom) if atom.id == id =>
            left->Array.setUnsafe(index, None)
            hold(atom)->ignore
          | _ => ()
          }
        )
        id
      | _ => name
      }
      named->Dict.set(name, id)
      id
    }
  let entries = []
  let upto = ref(0)
  // The line after the callout the last block was in, which the next block
  // outside it starts its gap from.
  let closing = ref(None)
  let leave = () => {
    closing.contents->Option.forEach(end => upto := end)
    closing := None
  }
  let empty = (line, ~inside) =>
    entries->Array.push((
      {gap: [], lines: [line], kind: Text(Paragraph), inside, refs: [""], atoms: []},
      inside ? Storage.quoted("") : "",
    ))
  let blanks = lines => !single && lines->Array.every(line => shape(line) == Blank)
  found->Array.forEach(({start, end, kind, text, inside}) => {
    if !inside {
      leave()
    }
    let own = source->Array.slice(~start=origin(start), ~end=origin(end))
    let code = own->Array.map(clean)->Array.join("\n")
    let gap = source->Array.slice(~start=upto.contents, ~end=origin(start))
    // One blank line parts a block from the block, the callout's start or
    // the frontmatter before it. Each other blank line is an empty paragraph.
    let gap = if blanks(gap) {
      let parted = gap->Array.length > 0 && (entries->Array.length > 0 || front != "")
      let split = parted ? gap->Array.length - 1 : gap->Array.length
      gap->Array.slice(~start=0, ~end=split)->Array.forEach(line => empty(line, ~inside))
      gap->Array.slice(~start=split)
    } else {
      gap
    }
    upto := origin(end)
    let whole = {gap, lines: own, kind, inside, refs: own, atoms: []}
    switch kind {
    | Start({upto: after}) =>
      closing := Some(origin(after))
      entries->Array.push((whole, code))
    | Text(Code(_)) => entries->Array.push((whole, inside ? Storage.quoted(code) : code))
    | Text(form) =>
      let marked = switch form {
      | Table(_) | Row => escape(text)
      | _ => Form.write(form, escape(text))
      }
      let row = swap(marked, name => "{{" ++ idOf(name) ++ "}}")
      let refs =
        lines
        ->Array.slice(~start, ~end)
        ->Array.map(line => swap(clean(line), name => mark(idOf(name))))
      let kept = {...whole, refs, atoms: refs->Array.flatMap(marks)}
      entries->Array.push((kept, inside ? Storage.quoted(row) : row))
    | Opaque(format) => entries->Array.push((whole, `:: {{${add(format, code)}}}`))
    | Noted({format, value}) => entries->Array.push((whole, `:: {{${add(format, value)}}}`))
    }
  })
  leave()
  // After the last block, each blank line is an empty paragraph. What
  // follows the last line break is no line.
  let rest = source->Array.slice(~start=upto.contents)
  let tail = if rest->Array.length > 0 && blanks(rest->Array.slice(~start=0, ~end=-1)) {
    rest->Array.slice(~start=0, ~end=-1)->Array.forEach(line => empty(line, ~inside=false))
    rest->Array.slice(~start=-1)
  } else {
    rest
  }
  let texts = entries->Array.map(Pair.second)
  let ids = switch base {
  | Some(base) => Identity.read(~base, texts, ~mint=mintBlock).blocks->Array.map(Pair.first)
  | None => texts->Array.map(_ => mintBlock())
  }
  let blocks = Dict.make()
  entries->Array.forEachWithIndex(((kept, _), index) =>
    blocks->Dict.set(ids->Array.getUnsafe(index), kept)
  )
  let id = base->Option.mapOr("page", base => base.id)
  let section: Section.t = {
    id,
    blocks: texts->Array.mapWithIndex((row, index) => (ids->Array.getUnsafe(index), row)),
    atoms,
    uses: base->Option.mapOr([], base => base.uses),
  }
  let given = Storage.write(Storage.read(section), ~id).blocks->Dict.fromArray
  {front, blocks, tail, section, given, rules, spelt}
}

// ── Writing back ────────────────────────────────────────────────────────

/** For each word of `a`, the word of `b` it matches in a longest common subsequence. */
let matched = (a: array<string>, b: array<string>) => {
  let found: array<option<int>> = Array.make(~length=a->Array.length, None)
  Diff.longest(a, b)->Array.forEach(((i, j)) => found->Array.setUnsafe(i, Some(j)))
  found
}

let capture = (found, index) =>
  found->RegExp.Result.matches->Array.get(index)->Option.flatMap(x => x)->Option.getOr("")

let leadMarked = /^(\s*(?:#{1,3}|\[\^[^\]\s]+\]:|(?:-|\d{1,9}\.)(?:\s+\[[ xX]\](?=\s|$))?)?\s*)(.*)$/
let leadPlain = /^(\s*)(.*)$/

/** A line's start, its indent or its marker, and its words. */
let parts = (line, ~marked) =>
  switch RegExp.exec(marked ? leadMarked : leadPlain, clean(line)) {
  | Some(found) => (capture(found, 0), Diff.words(capture(found, 1)))
  | None => ("", Diff.words(line))
  }

// A word that would start another block when it starts a line.
let opener = /^([-+*>]|\d+[.)]|#{1,6}|:{3,}|`{3,}|~{3,}|=+|-{3,}|\*{3,}|_{3,}|\[\^[^\]\s]+\]:)$/

/** The indent of the lines of a block of a list under its first: the width of its marker. */
let indentOf = (form: Doc.form) =>
  switch form {
  | Item | Task(_) => "  "
  | Numbered({number}) => " "->String.repeat(Int.toString(number)->String.length + 2)
  | _ => ""
  }

let isBlank = line => line->String.trim == ""

/**
 The lines of a text between its new lines. A new line at the end is not
 written, since markdown draws no break there. A line that would start
 another block takes a backslash.
*/
let hardLines = (text: string) => {
  let lines = text->String.split("\n")
  while lines->Array.length > 1 && lines->Array.at(-1)->Option.mapOr(false, isBlank) {
    lines->Array.pop->ignore
  }
  lines->Array.mapWithIndex((line, index) => {
    let line = index == 0 ? line : line->String.trimStart
    switch Diff.words(line)->Array.get(0) {
    | Some(word) if index > 0 && RegExp.test(opener, word) =>
      switch RegExp.exec(/^\d+/, line) {
      | Some(found) =>
        let digits = found->RegExp.Result.fullMatch->String.length
        line->String.slice(~start=0, ~end=digits) ++ "\\" ++ line->String.slice(~start=digits)
      | None => "\\" ++ line
      }
    | _ => line
    }
  })
}

/** A word that ends a line before a new line, with the backslash that writes the break. */
let hardWord = word => word ++ (Inline.breaks(word) ? "\\\\" : "\\")

/** A line of the file with its hard break taken off its last word. */
let softened = line => Inline.breaks(line) ? line->String.slice(~start=0, ~end=-1) : line

/** The lines of a block that the editor wrote, the first after its marker. */
let fresh = (form: Doc.form, text) => {
  let lines = hardLines(text)
  lines->Array.mapWithIndex((line, index) =>
    (index == 0 ? Form.lead(form) : indentOf(form)) ++ (
      index == lines->Array.length - 1 ? line : hardWord(line)
    )
  )
}

/**
 The edited text, broken into lines after the same words as `before`, and
 after each of its new lines.
*/
let rebroken = (before: array<string>, text: string, ~form: Doc.form) => {
  let lines =
    before->Array.mapWithIndex((line, i) =>
      parts(softened(line), ~marked=i == 0 && form != Paragraph)
    )
  let old = lines->Array.flatMap(Pair.second)
  let pieces = hardLines(text)->Array.map(line =>
    switch Diff.words(line) {
    | [] => [""]
    | words => words
    }
  )
  let fresh = pieces->Array.flat
  // The words that end a line before a new line.
  let hard = Set.make()
  pieces
  ->Array.reduceWithIndex(-1, (end, words, index) => {
    let end = end + words->Array.length
    if index < pieces->Array.length - 1 {
      hard->Set.add(end)
    }
    end
  })
  ->ignore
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
        (hard->Set.has(j) ||
          (!RegExp.test(opener, fresh->Array.getUnsafe(j + 1)) &&
          !Inline.breaks(fresh->Array.getUnsafe(j)))) =>
        breaks->Array.push((j, Some(i + 1)))
      | _ => ()
      }
    }
  })
  let soft = breaks->Array.map(Pair.first)
  let breaks =
    hard
    ->Set.values
    ->Iterator.toArray
    ->Array.filter(j => !(soft->Array.includes(j)))
    ->Array.map(j => (j, None))
    ->Array.concat(breaks)
    ->Array.toSorted(((a, _), (b, _)) => Int.compare(a, b))
  let indent = lines->Array.get(1)->Option.mapOr(indentOf(form), Pair.first)
  let written = (word, j) => hard->Set.has(j) ? hardWord(word) : word
  let out = []
  let from = ref(0)
  let starts = [(-1, Some(0)), ...breaks]
  starts->Array.forEachWithIndex(((_, line), k) => {
    let upto = switch starts->Array.get(k + 1) {
    | Some((next, _)) => next + 1
    | None => fresh->Array.length
    }
    let start = line->Option.mapOr(indent, line => Pair.first(lines->Array.getUnsafe(line)))
    let words =
      fresh
      ->Array.slice(~start=from.contents, ~end=upto)
      ->Array.mapWithIndex((word, at) => written(word, from.contents + at))
    out->Array.push(start ++ words->Array.join(" "))
    from := upto
  })
  out
}

/** The id of the atom that a row shows as a block. */
let shown = (row: string) => {
  let lead = Form.lead(Display)
  row->String.startsWith(lead)
    ? Inline.referenceAt(row, lead->String.length)
      ->Option.filter(((_, after)) => after == row->String.length)
      ->Option.map(Pair.first)
    : None
}

/** Whether a block of the file is an empty paragraph. */
let hollow = (kept: kept) =>
  kept.kind == Text(Paragraph) && kept.lines->Array.every(line => shape(line) == Blank)

/** A rule on the first line of a file. */
let topRule = "***"

/**
 A row's text as a file holds it, with a mark in place of each reference
 that `spelling` spells. Braces behind a backslash are text in the row: the
 file holds them bare, or guarded.
*/
let spelt = (text, rules, ~spelling: string => option<string>) =>
  outside(
    text,
    ~escaped=index =>
      if text->String.startsWithFrom("{{", index + 1) {
        switch guarded(text, index + 1, rules) {
        | Keep(size) =>
          Put(text->String.slice(~start=index + 1, ~end=index + 1 + size), index + 1 + size)
        | step => step
        }
      } else {
        Keep(2)
      },
    index =>
      switch Inline.referenceAt(text, index) {
      | Some((id, after)) if spelling(id)->Option.isSome => Put(mark(id), after)
      | _ => guarded(text, index, rules)
      },
  )->Pair.first

/**
 The file's text, from the section the editor holds. An inline atom whose
 value is a string is written as the file spelled it, or in its notation, or
 as `{{format value}}`. A display atom is written in its block notation.
*/
let write = (page: t, section: Section.t): string => {
  let doc = Storage.read(section)
  let atoms = section.atoms->Array.map(atom => (atom.id, atom))->Dict.fromArray
  let named =
    page.rules.formats->Array.length +
    page.rules.notations->Array.length +
    page.rules.ids->Array.length > 0
  // A host that names no form of an atom reads no reference back, so its text needs no guard.
  let rules = {...page.rules, ids: named ? section.atoms->Array.map(atom => atom.id) : []}
  // Whether the atom is as the file spelled it.
  let same = id =>
    switch (page.spelt->Dict.get(id), atoms->Dict.get(id)) {
    | (Some(spelt), Some({format, value: String(value)})) =>
      spelt.format == format && spelt.value == value
    | (Some(_), _) => false
    | (None, _) => true
    }
  let spelling = id =>
    switch (atoms->Dict.get(id), page.spelt->Dict.get(id)) {
    | (Some({value: String(_)}), Some(spelt)) if same(id) => Some(spelt.source)
    | (Some({format, value: String(value)}), _) => Some(inline(~format, ~value, rules))
    | (Some(_), _) => Some("{{" ++ id ++ "}}")
    | (None, _) => None
    }
  let spell = text => spelt(text, rules, ~spelling)
  let expand = lines =>
    lines
    ->Array.join("\n")
    ->swap(id => spelling(id)->Option.getOr("{{" ++ id ++ "}}"))
    ->String.split("\n")
  let plainLines = (form: Doc.form, row: string) =>
    switch form {
    | Callout(_) | Code(_) => Some(row->String.split("\n"))
    | Table(_) | Row => Some(expand(spell(row)->String.split("\n")))
    | _ => None
    }
  let display = (format, value) =>
    switch rules.notations->Array.find(notation =>
      notation.format == format && notation.block == Some(true)
    ) {
    | Some(notation) => [notation.start, ...value->String.split("\n"), notation.end]
    | None => value->String.split("\n")
    }
  let out = []
  let push = lines => lines->Array.forEach(line => out->Array.push(line))
  let previous = ref(None)
  // The lines that close the callout the last block is in, when it is in one.
  let open_ = ref(None)
  // Whether the last block is a callout's start.
  let started = ref(false)
  // The block each block follows in the file, and the one written last.
  let follows = Dict.make()
  page.section.blocks->Array.forEachWithIndex(((id, _), index) =>
    page.section.blocks
    ->Array.get(index - 1)
    ->Option.forEach(((before, _)) => follows->Dict.set(id, before))
  )
  let last = ref(None)
  // The blank line at the top of the body that is no empty paragraph, which
  // the first block takes.
  let top =
    page.section.blocks
    ->Array.findMap(((id, _)) => page.blocks->Dict.get(id)->Option.filter(kept => !hollow(kept)))
    ->Option.mapOr([], kept => kept.gap)
  // Whether the last block is an empty paragraph, and whether the frontmatter
  // or a block that is not one stands above it.
  let blank = ref(false)
  let held = ref(page.front != "")
  let close = () =>
    open_.contents->Option.forEach(lines => {
      push(lines)
      open_ := None
      previous := Some(Doc.Display)
      blank := false
    })
  section.blocks->Array.forEachWithIndex(((id, row), index) => {
    let block = doc.blocks->Array.getUnsafe(index)
    let form = block.form
    let inside = Doc.isIn(block)
    let start = Doc.isStart(block)
    if start || !inside {
      close()
    }
    let first = started.contents
    let own = inside ? Storage.inside(row)->Option.getOr(row) : row
    let text = Form.read(own)->Pair.second
    // Spaces before a paragraph would indent its line, and the reader would
    // keep the line as an opaque atom.
    let text = form == Paragraph ? text->String.replaceRegExp(/^ +/, "") : text
    let atom = start ? None : shown(own)
    let empty = form == Paragraph && text == "" && atom->Option.isNone
    let kept = page.blocks->Dict.get(id)
    // The gap of a block that is new, or that moved.
    let made = () =>
      switch (previous.contents, form) {
      | _ if first => []
      | (None, _) => []
      | (Some(was), form)
        if Doc.isListed(was) &&
        Doc.isListed(form) &&
        Doc.isNumbered(was) == Doc.isNumbered(form) => []
      | (Some(Table(_) | Row), Row) => []
      | _ => [""]
      }
    let stays = (kept: kept) => kept.inside == inside && follows->Dict.get(id) == last.contents
    // Whether the block written last was an empty paragraph in the file.
    let after =
      last.contents->Option.flatMap(id => page.blocks->Dict.get(id))->Option.mapOr(false, hollow)
    // A block keeps its gap only after the block it followed in the file,
    // when neither of them was emptied or filled.
    let gap = switch kept {
    | _ if empty => []
    | _ if first && inside => kept->Option.mapOr([], kept => kept.inside ? kept.gap : [])
    | _ if blank.contents =>
      switch kept {
      | _ if !held.contents => []
      | Some(kept) if stays(kept) && kept.gap->Array.length == 1 => kept.gap
      | _ => [""]
      }
    | _ if out->Array.length == 0 => top
    | Some(kept) if stays(kept) && !after && !hollow(kept) => kept.gap
    | _ => made()
    }
    let lines = switch (kept, atom) {
    | (_, Some(atom)) =>
      switch (atoms->Dict.get(atom), kept) {
      | (Some({format, value: String(value)}), Some({kind: Noted(was), lines}))
        if was.format == format && was.value == value => lines
      | (Some({value: String(value)}), Some({lines}))
        if lines->Array.map(clean)->Array.join("\n") == value => lines
      | (Some({format, value: String(value)}), _) => display(format, value)
      | _ => [""]
      }
    | (Some(kept), None) =>
      // The number a numbered item of the file takes now, when it keeps its
      // box.
      let renumbered = switch (kept.kind, form) {
      | (Text(Numbered(was)), Numbered(now)) if was.box == now.box && was.number != now.number =>
        Some(Int.toString(now.number))
      | _ => None
      }
      switch (kept.kind, plainLines(form, own), renumbered) {
      | _
        if page.given->Dict.get(id) == Some(row) &&
        Storage.row(block) == row &&
        kept.atoms->Array.every(same) =>
        kept.lines
      | (_, Some(lines), _) => lines
      | (Text(was), None, _) if was == form => expand(rebroken(kept.refs, spell(text), ~form))
      | (_, None, Some(number)) =>
        expand(rebroken(kept.refs, spell(text), ~form))->Array.mapWithIndex((line, index) =>
          index == 0 ? line->String.replaceRegExp(/\d{1,9}/, number) : line
        )
      | _ => expand(fresh(form, spell(text)))
      }
    | (None, None) => plainLines(form, own)->Option.getOr(expand(fresh(form, spell(text))))
    }
    // Dashes on the first line of a file would open a frontmatter.
    let lines =
      form == Rule && page.front == "" && out->Array.length == 0 && lines == fresh(Rule, "")
        ? [topRule]
        : lines
    push(gap)
    push(lines)
    previous := Some(atom->Option.isSome ? Doc.Display : form)
    blank := empty
    held := held.contents || !empty
    last := Some(id)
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

// ── A line ──────────────────────────────────────────────────────────────

/** A line of inline markdown as the editor holds it: its content, with a reference in place of each inline atom, and those atoms by id. */
type line = {content: Doc.text, atoms: dict<Doc.atom>}

/**
 A line of inline markdown, read with the host's `blocks`: their formats and
 notations make its inline atoms. A line is never a heading or an item, so
 `- a` stays text.
*/
let readLine = (markdown: string, ~blocks: array<Blocks.t>=[]): line => {
  let rules = rulesOf(Blocks.merge(blocks), ~ids=[])
  let atoms = Dict.make()
  let (marked, _) = outside(markdown, index =>
    switch starting(markdown, index, rules) {
    | Atom({format, value}, after, _) =>
      let id = "a" ++ Int.toString(atoms->Dict.keysToArray->Array.length + 1)
      atoms->Dict.set(id, {Doc.format, value: String(value), placement: Dict.make()})
      Put(mark(id), after)
    | Open(size) | Skip(size) => Keep(size)
    | Ref(_) | No => Keep(1)
    }
  )
  let row = escape(marked)->swap(id => "{{" ++ id ++ "}}")
  {content: Inline.read(row, ~notation=false).text, atoms}
}

/** A line written back with the host's `blocks`. An inline atom takes its first notation that reads back as the atom, or `{{format value}}`. */
let writeLine = (content: Doc.text, ~atoms: dict<Doc.atom>, ~blocks: array<Blocks.t>=[]) => {
  let rules = rulesOf(Blocks.merge(blocks), ~ids=[])
  let spelling = id =>
    atoms
    ->Dict.get(id)
    ->Option.map(({format, value}) =>
      switch value {
      | String(value) => inline(~format, ~value, rules)
      | _ => "{{" ++ id ++ "}}"
      }
    )
  spelt(Inline.write(content, ~notation=false), rules, ~spelling)->swap(id =>
    spelling(id)->Option.getOr("{{" ++ id ++ "}}")
  )
}
