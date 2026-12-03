// One line of inline markdown, read into runs and written back out of them.
// The reader follows CommonMark: a run of `*` or `_` opens or closes by the
// characters on each side of it, a bracket is a link only when its href
// follows, and a marker that pairs with nothing is text. Nothing it meets is
// an error. The written form is canonical: `**bold**`, `_italic_`,
// `` `code` `` and `[text](href)`, nested link outside, then bold, then
// italic, then code. In the notation the line may carry markers, `|` for
// the caret and `{` `}` for a selection, at any place; where a marker sits
// among the delimiters says which marks it holds. On the port there are no
// markers: those characters are text. Without references, as in a block
// editor, `{{id}}` is text too.

type marker = Caret | Open | Close

// A marker read off the line: where it sits in the plain text, and the
// marks open around it.
type found = {marker: marker, offset: int, kinds: array<Doc.kind>}

type read = {text: Doc.text, markers: array<found>}

// A run of `*` or `_`. A closer takes its characters from its start and an
// opener from its end; what neither takes is text.
type run = {
  char: string,
  at: int,
  size: int,
  canOpen: bool,
  canClose: bool,
  mutable front: int,
  mutable back: int,
  mutable live: bool,
  mutable opens: array<(int, Doc.kind)>,
  mutable closes: array<int>,
}

type bracket = {at: int, mutable active: bool}

type piece =
  | Text(string)
  | Escaped(string, int)
  | Marker(marker)
  | Ref(string, string)
  | Delimiters(run)
  | Bracket(bracket)
  | Start(int, Doc.kind, array<int>)
  | Stop(int, Doc.kind, array<int>)

// A reference: an id between double braces. Read before the markers, so
// `{{{a}}}` is a selected reference.
let reference = /\{\{([A-Za-z0-9_-]+)\}\}/y

/** The reference that starts at `at`: its id and the index after it. */
let referenceAt = (source: string, at: int) => {
  reference->RegExp.setLastIndex(at)
  reference
  ->RegExp.exec(source)
  ->Option.map(found => (
    found->RegExp.Result.matches->Array.getUnsafe(0)->Option.getOr(""),
    at + found->RegExp.Result.fullMatch->String.length,
  ))
}

/**
 The run of backticks at `at`: the index after it, and the start of the run
 that closes its code span. Only a run of the same size closes it. With no
 such run, the backticks are text.
*/
let backticks = (source: string, at: int) => {
  let length = source->String.length
  let rec stop = end => end < length && source->String.charAt(end) == "`" ? stop(end + 1) : end
  let end = stop(at)
  let rec look = from =>
    if from >= length {
      None
    } else if source->String.charAt(from) == "`" {
      let after = stop(from)
      after - from == end - at ? Some(from) : look(after)
    } else {
      look(from + 1)
    }
  (end, look(end))
}

/** The index after the code span that starts at `at`, or after its backticks when nothing closes them. */
let codeEnd = (source: string, at: int) =>
  switch backticks(source, at) {
  | (end, Some(close)) => close + end - at
  | (end, None) => end
  }

let punctuation = /^[!-\/:-@\[-`{-~\p{P}\p{S}]$/u
let ascii = /^[!-\/:-@\[-`{-~]$/
let space = (c: string) => c == "" || c->String.trim == ""
let punct = (c: string) => punctuation->RegExp.test(c)
let alnum = (c: string) => c != "" && !space(c) && !punct(c)

// Whether a run of `char` between `previous` and `following` can open and
// can close, as CommonMark's flanking says. An empty character is the edge
// of the line. A `_` inside a word does neither.
let flanks = (~char, ~previous, ~following) => {
  let left = !space(following) && (!punct(following) || space(previous) || punct(previous))
  let right = !space(previous) && (!punct(previous) || space(following) || punct(following))
  char == "*"
    ? (left, right)
    : (left && (!right || punct(previous)), right && (!left || punct(following)))
}

let remaining = (run: run) => run.size - run.front - run.back

let range = (start, count) => Array.fromInitializer(~length=count, i => start + i)

// CommonMark's rule of three: a run that can both open and close does not
// pair with one whose sizes sum to a multiple of three, unless both are.
let pairs = (opener: run, closer: run) =>
  opener.char == closer.char &&
    !(
      (opener.canClose || closer.canOpen) &&
      mod(opener.size + closer.size, 3) == 0 &&
      !(mod(opener.size, 3) == 0 && mod(closer.size, 3) == 0)
    )

// Pairs the runs given in line order, nearest opener first. Two and two
// make bold, one and one italic. A run between a pair, and a run left
// over, are text.
let emphasis = (runs: array<run>, ~mint: unit => int) => {
  runs->Array.forEachWithIndex((closer, at) =>
    if closer.live && closer.canClose {
      let looking = ref(true)
      while looking.contents && remaining(closer) > 0 {
        let rec find = index =>
          if index < 0 {
            None
          } else {
            let opener = runs->Array.getUnsafe(index)
            opener.live && opener.canOpen && remaining(opener) > 0 && pairs(opener, closer)
              ? Some(index)
              : find(index - 1)
          }
        switch find(at - 1) {
        | Some(index) =>
          let opener = runs->Array.getUnsafe(index)
          let use = remaining(opener) >= 2 && remaining(closer) >= 2 ? 2 : 1
          let id = mint()
          let kind: Doc.kind = use == 2 ? Bold : Italic
          opener.back = opener.back + use
          closer.front = closer.front + use
          opener.opens = Array.concat([(id, kind)], opener.opens)
          closer.closes->Array.push(id)
          for between in index + 1 to at - 1 {
            (runs->Array.getUnsafe(between)).live = false
          }
          if remaining(opener) == 0 {
            opener.live = false
          }
        | None => looking := false
        }
      }
      if remaining(closer) == 0 || !closer.canOpen {
        closer.live = false
      }
    }
  )
  runs->Array.forEach(run => run.live = false)
}

// Reads a line, and says which characters of it were taken as markup:
// the delimiters a pair used, the backslash of an escape, a code span's
// backticks and a link's brackets and parentheses.
let parse = (source: string, ~notation: bool, ~references=true): (read, array<int>) => {
  let length = source->String.length
  let pieces: array<piece> = []
  let brackets: array<int> = []
  let next = ref(0)
  let mint = () => {
    next := next.contents + 1
    next.contents
  }
  let char = at => source->String.charAt(at)
  let marks = at =>
    notation &&
    switch char(at) {
    | "|" => true
    | "{" => referenceAt(source, at)->Option.isNone
    | "}" => char(at - 1) != "}" && char(at + 1) != "}"
    | _ => false
    }
  // The character before a piece, looking through markers.
  let rec before = index =>
    switch pieces->Array.get(index) {
    | None => ""
    | Some(Marker(_)) => before(index - 1)
    | Some(Text(text)) => text->String.slice(~start=-1)
    | Some(Escaped(c, _)) => c
    | Some(Ref(_)) => "}"
    | Some(Delimiters(run)) => run.char
    | Some(Bracket(_)) => "["
    | Some(Start(_, Code, _) | Stop(_, Code, _)) => "`"
    | Some(Start(_)) => "["
    | Some(Stop(_)) => ")"
    }
  let rec after = at => at >= length ? "" : marks(at) ? after(at + 1) : char(at)
  let push = piece => pieces->Array.push(piece)
  let runsFrom = index =>
    pieces
    ->Array.slice(~start=index)
    ->Array.filterMap(piece =>
      switch piece {
      | Delimiters(run) => Some(run)
      | _ => None
      }
    )
  // An href in parentheses right after `at`: its text and the index of
  // its closing parenthesis.
  let href = at =>
    if char(at) != "(" {
      None
    } else {
      let rec look = (index, text) =>
        if index >= length {
          None
        } else {
          switch char(index) {
          | "\\" if index + 1 < length => look(index + 2, text ++ char(index + 1))
          | ")" => Some((text, index))
          | c => look(index + 1, text ++ c)
          }
        }
      look(at + 1, "")
    }
  let index = ref(0)
  while index.contents < length {
    let at = index.contents
    let c = char(at)
    switch c {
    | "\\" if ascii->RegExp.test(char(at + 1)) =>
      push(Escaped(char(at + 1), at))
      index := at + 2
    | "{" if referenceAt(source, at)->Option.isSome =>
      let (id, after) = referenceAt(source, at)->Option.getUnsafe
      let whole = source->String.slice(~start=at, ~end=after)
      push(references ? Ref(id, whole) : Text(whole))
      index := after
    | "|" | "{" | "}" if notation =>
      push(
        Marker(
          switch c {
          | "|" => Caret
          | "{" => Open
          | _ => Close
          },
        ),
      )
      index := at + 1
    | "`" =>
      let (end, close) = backticks(source, at)
      let size = end - at
      switch close {
      | Some(close) =>
        let id = mint()
        push(Start(id, Code, range(at, size)))
        // CommonMark drops one space inside each fence when both are there
        // and the span is not all spaces.
        let inner = source->String.slice(~start=end, ~end=close)
        let padded =
          inner->String.length >= 2 &&
          inner->String.startsWith(" ") &&
          inner->String.endsWith(" ") &&
          inner->String.trim != ""
        let inside = ref(padded ? end + 1 : end)
        let close = padded ? close - 1 : close
        while inside.contents < close {
          let i = inside.contents
          let c = char(i)
          if notation && c == "\\" && ["|", "{", "}"]->Array.includes(char(i + 1)) {
            push(Escaped(char(i + 1), i))
            inside := i + 2
          } else if marks(i) {
            push(
              Marker(
                switch c {
                | "|" => Caret
                | "{" => Open
                | _ => Close
                },
              ),
            )
            inside := i + 1
          } else {
            push(Text(c))
            inside := i + 1
          }
        }
        let close = padded ? close + 1 : close
        push(Stop(id, Code, range(close, size)))
        index := close + size
      | None =>
        push(Text(source->String.slice(~start=at, ~end)))
        index := end
      }
    | "*" | "_" =>
      let rec stop = end => end < length && char(end) == c ? stop(end + 1) : end
      let end = stop(at)
      let previous = before(pieces->Array.length - 1)
      let following = after(end)
      let (canOpen, canClose) = flanks(~char=c, ~previous, ~following)
      let run = {
        char: c,
        at,
        size: end - at,
        canOpen,
        canClose,
        front: 0,
        back: 0,
        live: true,
        opens: [],
        closes: [],
      }
      // In the notation, a caret's pending mark is an empty pair around it,
      // `**|**`, which CommonMark would not pair. A run that follows one of
      // its character and size with only markers between closes it.
      let rec empty = (index, marked) =>
        switch pieces->Array.get(index) {
        | Some(Marker(_)) => empty(index - 1, true)
        | Some(Delimiters(inner)) if remaining(inner) == 0 => empty(index - 1, marked)
        | Some(Delimiters(opener))
          if marked &&
          opener.live &&
          opener.char == c &&
          opener.size == run.size &&
          remaining(opener) == opener.size =>
          Some(opener)
        | _ => None
        }
      switch notation ? empty(pieces->Array.length - 1, false) : None {
      | Some(opener) if run.size <= 2 =>
        let id = mint()
        let kind: Doc.kind = run.size == 2 ? Bold : Italic
        opener.back = opener.size
        opener.opens = [(id, kind)]
        opener.live = false
        run.front = run.size
        run.closes->Array.push(id)
        run.live = false
      | _ => ()
      }
      push(Delimiters(run))
      index := end
    | "[" =>
      brackets->Array.push(pieces->Array.length)
      push(Bracket({at, active: true}))
      index := at + 1
    | "]" =>
      switch brackets->Array.pop {
      | Some(opener) =>
        switch (pieces->Array.getUnsafe(opener), href(at + 1)) {
        | (Bracket({active: true, at: start}), Some((text, close))) =>
          let id = mint()
          emphasis(runsFrom(opener + 1), ~mint)
          pieces->Array.set(opener, Start(id, Link(text), [start]))
          push(Stop(id, Link(text), [at, at + 1, close]))
          brackets->Array.forEach(index =>
            switch pieces->Array.getUnsafe(index) {
            | Bracket(bracket) => bracket.active = false
            | _ => ()
            }
          )
          index := close + 1
        | _ =>
          push(Text("]"))
          index := at + 1
        }
      | None =>
        push(Text("]"))
        index := at + 1
      }
    | _ =>
      push(Text(c))
      index := at + 1
    }
  }
  emphasis(runsFrom(0), ~mint)

  let text = ref("")
  let marks: array<Doc.mark> = []
  let markers: array<found> = []
  let taken: array<int> = []
  let held: array<(int, Doc.kind, int)> = []
  let start = (id, kind) => held->Array.push((id, kind, text.contents->String.length))
  let stop = id =>
    switch held->Array.findIndex(((other, _, _)) => other == id) {
    | -1 => ()
    | at =>
      let (_, kind, begin) = held->Array.getUnsafe(at)
      held->Array.splice(~start=at, ~remove=1, ~insert=[])
      let end = text.contents->String.length
      if end > begin {
        marks->Array.push({kind, start: begin, stop: end})
      }
    }
  pieces->Array.forEach(piece =>
    switch piece {
    | Text(more) => text := text.contents ++ more
    | Escaped(c, at) =>
      taken->Array.push(at)
      text := text.contents ++ c
    | Marker(marker) =>
      markers->Array.push({
        marker,
        offset: text.contents->String.length,
        kinds: Runs.sorted(held->Array.map(((_, kind, _)) => kind)),
      })
    | Ref(id, whole) =>
      let begin = text.contents->String.length
      text := text.contents ++ whole
      marks->Array.push({kind: Ref(id), start: begin, stop: text.contents->String.length})
    | Delimiters(run) =>
      run.closes->Array.forEach(stop)
      text := text.contents ++ run.char->String.repeat(remaining(run))
      run.opens->Array.forEach(((id, kind)) => start(id, kind))
      range(run.at, run.front)->Array.forEach(at => taken->Array.push(at))
      range(run.at + run.size - run.back, run.back)->Array.forEach(at => taken->Array.push(at))
    | Bracket(_) => text := text.contents ++ "["
    | Start(id, kind, at) =>
      at->Array.forEach(at => taken->Array.push(at))
      start(id, kind)
    | Stop(id, _, at) =>
      at->Array.forEach(at => taken->Array.push(at))
      stop(id)
    }
  )
  ({text: Runs.normalize({text: text.contents, marks}), markers}, taken)
}

let read = (source: string, ~notation=true, ~references=true): read => {
  let (read, _) = parse(source, ~notation, ~references)
  read
}

// Whether a line ends in a backslash that no backslash before it escapes:
// a hard break in markdown when another line of the block follows.
let breaks = (line: string) => {
  let rec count = at => at >= 0 && line->String.charAt(at) == "\\" ? 1 + count(at - 1) : 0
  mod(count(line->String.length - 1), 2) == 1
}

let escapeHref = (href: string) => href->String.replaceRegExp(/[\\)]/g, "\\$&")

// An italic opens and closes with `_`, unless a letter or a digit stands
// against it, where CommonMark lets only `*` open and close.
let italic = (content: Doc.text, offset: int) => {
  let rec stop = at =>
    at < content.text->String.length && Runs.has(Runs.at(content, at), Italic) ? stop(at + 1) : at
  let close = stop(offset)
  alnum(content.text->String.charAt(offset - 1)) || alnum(content.text->String.charAt(close))
    ? "*"
    : "_"
}

// The fences of a code span: one backtick more than its longest run of
// backticks, and a space inside each where the text starts or ends with a
// backtick, or starts and ends with a space.
let fences = (code: string) => {
  let longest =
    code
    ->String.match(/`+/g)
    ->Option.getOr([])
    ->Array.reduce(0, (most, run) => Math.Int.max(most, run->Option.getOr("")->String.length))
  let fence = "`"->String.repeat(longest + 1)
  let padded =
    code->String.startsWith("`") ||
    code->String.endsWith("`") ||
    (code->String.startsWith(" ") && code->String.endsWith(" ") && code->String.trim != "")
  padded ? (fence ++ " ", " " ++ fence) : (fence, fence)
}

// The text of the code span that starts at `offset`.
let codeAt = (content: Doc.text, offset: int) => {
  let rec stop = at =>
    at < content.text->String.length && Runs.has(Runs.at(content, at), Code) ? stop(at + 1) : at
  content.text->String.slice(~start=offset, ~end=stop(offset))
}

let opening = (kind: Doc.kind, ~italic="_") =>
  switch kind {
  | Bold => "**"
  | Italic => italic
  | Code => "`"
  | Link(_) => "["
  | Ref(_) => ""
  }

let closing = (kind: Doc.kind, ~italic="_") =>
  switch kind {
  | Bold => "**"
  | Italic => italic
  | Code => "`"
  | Link(href) => `](${escapeHref(href)})`
  | Ref(_) => ""
  }

// A marker to write: the caret with the marks it holds, or one end of a
// selection.
type point = {marker: marker, offset: int, kinds: array<Doc.kind>}

let prefixOf = (a: array<Doc.kind>, b: array<Doc.kind>) =>
  a->Array.length <= b->Array.length &&
    a->Array.everyWithIndex((kind, index) => b->Array.get(index) == Some(kind))

let delimiters = ["*", "_", "`", "[", "]", "\\"]

// Writes the runs, with a backslash before every character of the text
// that `escaped` names, and says where each other delimiter of the text
// landed in the output, so that the reader can be asked about it.
let render = (content: Doc.text, ~points, ~notation, ~references, ~escaped: array<bool>) => {
  let text = content.text
  let length = text->String.length
  let boundaries = [0, length]
  content.marks->Array.forEach(mark => {
    boundaries->Array.push(mark.start)
    boundaries->Array.push(mark.stop)
  })
  points->Array.forEach((point: point) => boundaries->Array.push(point.offset))
  let sorted = boundaries->Array.toSorted(Int.compare)
  let boundaries =
    sorted->Array.filterWithIndex((offset, index) =>
      index == 0 || sorted->Array.getUnsafe(index - 1) != offset
    )
  let out = ref("")
  let bare: array<(int, int)> = []
  let stack: array<Doc.kind> = []
  let ends: array<string> = []
  let emit = piece => out := out.contents ++ piece
  let pop = () =>
    switch (stack->Array.pop, ends->Array.pop) {
    | (Some(_), Some(close)) => emit(close)
    | _ => ()
    }
  let push = (kind, offset) => {
    let (open_, close) = switch kind {
    | Doc.Italic =>
      let italic = italic(content, offset)
      (opening(kind, ~italic), closing(kind, ~italic))
    | Code => fences(codeAt(content, offset))
    | _ => (opening(kind), closing(kind))
    }
    stack->Array.push(kind)
    ends->Array.push(close)
    emit(open_)
  }
  let stateIs = kinds => stack == kinds
  let literal = (from, to, ~kinds) => {
    let code = Runs.has(kinds, Code)
    let ref = kinds->Array.some(Runs.isRef)
    let link = kinds->Array.some(kind =>
      switch kind {
      | Link(_) => true
      | _ => false
      }
    )
    for at in from to to - 1 {
      let c = text->String.charAt(at)
      if ref {
        emit(c)
      } else if code {
        emit(notation && ["|", "{", "}"]->Array.includes(c) ? "\\" ++ c : c)
      } else if notation && ["|", "{", "}"]->Array.includes(c) {
        emit("\\" ++ c)
      } else if !notation && references && c == "{" && text->String.charAt(at + 1) == "{" {
        emit("\\{")
      } else if link && (c == "[" || c == "]") {
        emit("\\" ++ c)
      } else if escaped->Array.getUnsafe(at) {
        emit("\\" ++ c)
      } else {
        if delimiters->Array.includes(c) {
          bare->Array.push((out.contents->String.length, at))
        }
        emit(c)
      }
    }
  }
  boundaries->Array.forEachWithIndex((offset, index) => {
    let target = offset < length ? Runs.at(content, offset) : []
    let here = points->Array.filter((point: point) => point.offset == offset)
    let caret = here->Array.find(point => point.marker == Caret)
    let opens = here->Array.some(point => point.marker == Open)
    let closes = here->Array.some(point => point.marker == Close)
    let placed = ref(false)
    let place = () =>
      switch caret {
      | Some(point) if !placed.contents && stateIs(point.kinds) =>
        emit("|")
        placed := true
      | _ => ()
      }
    place()
    while !prefixOf(stack, target) {
      pop()
      place()
    }
    if closes {
      emit("}")
    }
    if opens {
      emit("{")
    }
    target->Array.forEach(kind => {
      if !Runs.has(stack, kind) {
        push(kind, offset)
        place()
      }
    })
    switch caret {
    | Some(point) if !placed.contents =>
      // No state on the way holds the caret's marks: open the missing ones
      // around it, empty.
      let extra = point.kinds->Array.filter(kind => !Runs.has(stack, kind))
      extra->Array.forEach(kind => emit(opening(kind)))
      emit("|")
      extra->Array.toReversed->Array.forEach(kind => emit(closing(kind)))
      placed := true
    | _ => ()
    }
    switch boundaries->Array.get(index + 1) {
    | Some(next) => literal(offset, next, ~kinds=target)
    | None => ()
    }
  })
  (out.contents, bare)
}

// Writes a delimiter of the text bare, unless the reader would take it as
// markup. Then it takes a backslash, and so does its partner, since the
// reader took both. An escape only removes markup, so this ends.
let write = (
  content: Doc.text,
  ~points: array<point>=[],
  ~notation=true,
  ~references=true,
): string => {
  let escaped = Array.make(~length=content.text->String.length, false)
  let rec settle = () => {
    let (out, bare) = render(content, ~points, ~notation, ~references, ~escaped)
    let (_, taken) = parse(out, ~notation, ~references)
    let more = bare->Array.filter(((at, _)) => taken->Array.includes(at))
    if more->Array.length == 0 {
      out
    } else {
      more->Array.forEach(((_, offset)) => escaped->Array.setUnsafe(offset, true))
      settle()
    }
  }
  settle()
}
