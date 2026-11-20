// A numbered list is numbered blocks one after another, all in a callout
// or all out of one. Any other block ends it, and so does the edge of a
// callout. The list starts at the number of its first item, and each item
// under it takes the next number.

// The number a numbered block takes under `above`, when it goes on the
// list `above` is in.
let after = (above: option<Doc.block>, block: Doc.block): option<int> =>
  switch (above, block.form) {
  | (Some({form: Numbered({number})} as above), Numbered(_))
    if Doc.isIn(above) == Doc.isIn(block) =>
    Some(number + 1)
  | _ => None
  }

// The blocks with each numbered item under the first of its list holding
// the number after the one above it.
let renumber = (blocks: array<Doc.block>): array<Doc.block> => {
  let out = []
  blocks->Array.forEach(block =>
    out->Array.push(
      switch (after(out->Array.at(-1), block), block.form) {
      | (Some(number), Numbered(numbered)) if numbered.number != number => {
          ...block,
          form: Numbered({...numbered, number}),
        }
      | _ => block
      },
    )
  )
  out
}

// The form of a numbered item that starts a list at one.
let first: Doc.form = Numbered({number: 1, box: None})
