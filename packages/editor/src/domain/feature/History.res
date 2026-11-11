// What undo and redo go back through: each step is the document before an
// act and after it. Typing in one block joins one step until a space or a
// punctuation mark ends the word, or the caret moves.

type step = {before: Doc.t, after: Doc.t}

// The word being typed: its block and its text so far.
type word = {block: Doc.id, text: string}

type t = {past: array<step>, future: array<step>, word: option<word>}

let limit = 200

let empty = {past: [], future: [], word: None}

let changes = (before: Doc.t, after: Doc.t) =>
  before.blocks != after.blocks || before.atoms != after.atoms || before.uses != after.uses

// A shortcut's own `typed` document only serves the next backspace.
let kept = (doc: Doc.t): Doc.t => {...doc, shortcut: ?None}

// The text an act typed at a caret, when it typed and did nothing else: one
// block changed, its text gained characters at the caret, and the caret
// went to their end.
let typed = (before: Doc.t, after: Doc.t): option<word> =>
  switch (before.selection, after.selection) {
  | (Some({anchor, focus}), Some(next))
    if anchor == focus &&
    next.anchor == next.focus &&
    next.focus.block == focus.block &&
    before.atoms == after.atoms &&
    before.uses == after.uses &&
    before.blocks->Array.length == after.blocks->Array.length =>
    let others = before.blocks->Array.everyWithIndex((block, index) => {
      let other = after.blocks->Array.getUnsafe(index)
      block.id == focus.block ? block.id == other.id && block.form == other.form : block == other
    })
    switch (Doc.block(before, focus.block), Doc.block(after, focus.block)) {
    | (Some(was), Some(is)) if others =>
      let old = was.content.text
      let new = is.content.text
      let size = new->String.length - old->String.length
      let start = focus.offset
      let text = new->String.slice(~start, ~end=start + size)
      size > 0 &&
      next.focus.offset == start + size &&
      new == old->String.slice(~start=0, ~end=start) ++ text ++ old->String.slice(~start)
        ? Some({block: focus.block, text})
        : None
    | _ => None
    }
  | _ => None
  }

let ended = /[\s\p{P}]$/u

// Records an act. An act that changes no block, atom or use records
// nothing, and a move of the caret ends the word.
let record = (history: t, ~before: Doc.t, ~after: Doc.t): t =>
  if !changes(before, after) {
    before.selection == after.selection ? history : {...history, word: None}
  } else {
    let typed = typed(before, after)
    switch (history.word, typed, history.past->Array.at(-1)) {
    | (Some(word), Some(next), Some(last))
      if word.block == next.block && !RegExp.test(ended, word.text) =>
      let past = history.past->Array.slice(~start=0, ~end=-1)
      past->Array.push({before: last.before, after: kept(after)})
      {past, future: [], word: Some({block: word.block, text: word.text ++ next.text})}
    | _ =>
      let past = history.past->Array.concat([{before: kept(before), after: kept(after)}])
      let count = past->Array.length
      {
        past: count > limit ? past->Array.slice(~start=count - limit) : past,
        future: [],
        word: typed,
      }
    }
  }

// Ends the word, for a row that landed.
let close = (history: t): t => {...history, word: None}

// The step to undo, and the history after it.
let undo = (history: t): option<(step, t)> =>
  history.past
  ->Array.at(-1)
  ->Option.map(step => (
    step,
    {
      past: history.past->Array.slice(~start=0, ~end=-1),
      future: history.future->Array.concat([step]),
      word: None,
    },
  ))

// The step to redo, and the history after it.
let redo = (history: t): option<(step, t)> =>
  history.future
  ->Array.at(-1)
  ->Option.map(step => (
    step,
    {
      past: history.past->Array.concat([step]),
      future: history.future->Array.slice(~start=0, ~end=-1),
      word: None,
    },
  ))
