// Three-way merges with no drawing in them: a value whole, a placement
// field by field, and a text by the spans each side changed. Original is
// the version both sides started from, local the person's, and remote the
// one that stands.

open Editor

type merged<'v> = Merged('v) | Conflict

// A side that changed alone wins, and the same change on both sides
// agrees.
let whole = (~original, ~local, ~remote) =>
  if local == original || local == remote {
    Merged(remote)
  } else if remote == original {
    Merged(local)
  } else {
    Conflict
  }

// Each field merges whole. A field a side does not hold is missing there,
// and a missing result removes the field.
let placement = (~original: dict<JSON.t>, ~local: dict<JSON.t>, ~remote: dict<JSON.t>): merged<
  dict<JSON.t>,
> => {
  let keys =
    [original, local, remote]
    ->Array.flatMap(Dict.keysToArray)
    ->Array.reduce([], (keys, key) => keys->Array.includes(key) ? keys : keys->Array.concat([key]))
  keys->Array.reduce(Merged(Dict.make()), (merged, key) =>
    switch merged {
    | Conflict => Conflict
    | Merged(into) =>
      switch whole(
        ~original=original->Dict.get(key),
        ~local=local->Dict.get(key),
        ~remote=remote->Dict.get(key),
      ) {
      | Merged(Some(value)) =>
        into->Dict.set(key, value)
        Merged(into)
      | Merged(None) => Merged(into)
      | Conflict => Conflict
      }
    }
  )
}

// One side's change to a text: the span of the original it replaces, and
// what it puts there.
type change = {start: int, stop: int, text: string}

let change = (original: string, side: string) => {
  let size = Math.Int.min(original->String.length, side->String.length)
  let prefix = Edit.commonPrefix(original, side, ~max=size)
  let suffix = Edit.commonSuffix(original, side, ~max=size - prefix)
  {
    start: prefix,
    stop: original->String.length - suffix,
    text: side->String.slice(~start=prefix, ~end=side->String.length - suffix),
  }
}

// Two changes that do not overlap both land, and overlapping changes
// conflict. Two insertions at one place land the person's first.
let text = (~original: string, ~local: string, ~remote: string): merged<string> =>
  switch whole(~original, ~local, ~remote) {
  | Merged(text) => Merged(text)
  | Conflict =>
    let mine = change(original, local)
    let theirs = change(original, remote)
    if mine.start < theirs.stop && theirs.start < mine.stop {
      Conflict
    } else {
      let (first, second) =
        (theirs.start, theirs.stop) < (mine.start, mine.stop) ? (theirs, mine) : (mine, theirs)
      Merged(
        original->String.slice(~start=0, ~end=first.start) ++
        first.text ++
        original->String.slice(~start=first.stop, ~end=second.start) ++
        second.text ++
        original->String.slice(~start=second.stop),
      )
    }
  }
