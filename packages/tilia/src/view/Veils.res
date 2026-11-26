// What the view draws folded in a block's text, while no caret touches it:
// a reference to a footnote, and the prefix of a marked code span. A caret
// touches a veil at its start, inside it and at its end, and the view then
// draws the source as text. The model holds the source as plain text either
// way.

// Named before `open Editor`, whose `Blocks` shadows this package's.
module ViewBlocks = Blocks

open Editor

// `[^label]` in a block's text: a reference to the footnote of that label.
type reference = {label: string, start: int, stop: int}

// A footnote that a reference names and a definition holds: its number,
// and the block that holds its first reference.
type footnote = {number: int, first: Doc.id}

// A reference's label holds no space and no `]`, as a definition's does.
let referenced = /\[\^([^\]\s]+)\]/g

// The references in a text, outside its code spans. A reference that
// another mark cuts in two is text.
let references = (content: Doc.text): array<reference> => {
  let out = []
  let at = ref(0)
  Runs.segments(content)->Array.forEach(((text, kinds)) => {
    let start = at.contents
    at := start + text->String.length
    if !(kinds->Array.some(kind => kind == Code || Runs.isRef(kind))) {
      referenced->RegExp.setLastIndex(0)
      let rec go = () =>
        switch referenced->RegExp.exec(text) {
        | Some(found) =>
          let index = found->RegExp.Result.index
          let whole = found->RegExp.Result.fullMatch
          found
          ->RegExp.Result.matches
          ->Array.getUnsafe(0)
          ->Option.forEach(label =>
            out->Array.push({
              label,
              start: start + index,
              stop: start + index + whole->String.length,
            })
          )
          go()
        | None => ()
        }
      go()
    }
  })
  out
}

// The footnotes of a document, by label. A label that a definition holds
// takes the next number at its first reference, in the order of the
// blocks. A reference to a label that no definition holds takes none.
let number = (blocks: array<Doc.block>): dict<footnote> => {
  let defined = Set.make()
  blocks->Array.forEach(block =>
    switch block.form {
    | Footnote(label) => defined->Set.add(label)
    | _ => ()
    }
  )
  let out = Dict.make()
  let next = ref(1)
  blocks->Array.forEach(block =>
    if !Doc.isPlain(block) {
      references(block.content)->Array.forEach(({label}) =>
        if defined->Set.has(label) && !(out->Dict.has(label)) {
          out->Dict.set(label, {number: next.contents, first: block.id})
          next := next.contents + 1
        }
      )
    }
  )
  out
}

// A code span that a host's mark names: its range, how many of its first
// characters the view folds, and its classes.
type marked = {start: int, stop: int, fold: int, className: string}

// The word that names a mark, between the prefix and the first space.
let word = /^([\p{L}\p{N}-]+) /u

// The mark of a code span whose text starts with one of the host's
// prefixes, the longest that fits. The prefix and one space fold. A word
// and a space after the prefix fold too, and add the class of their mark.
// With no space after the prefix, the prefix alone folds. A span whose text
// up to its first space is not a word draws as plain code.
let markOf = (text: string, ~marks: array<ViewBlocks.mark>) =>
  marks
  ->Array.filter(mark => mark.prefix != "" && text->String.startsWith(mark.prefix))
  ->Array.reduce(None, (best: option<ViewBlocks.mark>, mark) =>
    switch best {
    | Some(best) if best.prefix->String.length >= mark.prefix->String.length => Some(best)
    | _ => Some(mark)
    }
  )
  ->Option.flatMap(mark => {
    let size = mark.prefix->String.length
    let rest = text->String.slice(~start=size)
    let base = "code--" ++ mark.name
    switch word->RegExp.exec(rest) {
    | _ if rest->String.startsWith(" ") => Some((size + 1, base))
    | Some(found) =>
      found
      ->RegExp.Result.matches
      ->Array.getUnsafe(0)
      ->Option.map(named => (
        size + found->RegExp.Result.fullMatch->String.length,
        `${base} ${base}-${named}`,
      ))
    | None if rest->String.includes(" ") => None
    | None => Some((size, base))
    }
  })

// The code spans of a text that a host's mark names.
let marked = (content: Doc.text, ~marks: array<ViewBlocks.mark>): array<marked> =>
  marks->Array.length == 0
    ? []
    : content.marks->Array.filterMap(mark =>
        switch mark.kind {
        | Code =>
          content.text
          ->String.slice(~start=mark.start, ~end=mark.stop)
          ->markOf(~marks)
          ->Option.map(((fold, className)) => {
            start: mark.start,
            stop: mark.stop,
            fold,
            className,
          })
        | _ => None
        }
      )

// Whether a caret at one of `carets` touches the range.
let touched = (carets: array<int>, ~start, ~stop) =>
  carets->Array.some(at => at >= start && at <= stop)
