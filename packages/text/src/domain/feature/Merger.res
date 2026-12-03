// The default three-way merge of a section, so that no host writes one.
// Original, or base, is the version both sides started from, local the
// person's, and remote the one that stands. The blocks, the atoms and the
// uses merge by key. The remote order stands, and an entry that only the
// local holds goes after the entry it followed there. An entry that both
// sides changed goes to its entry merge, and the local entry stays on a
// conflict.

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

// A word with the space after it, or the space a text starts with, so the
// tokens joined give the text back.
let tokens = (text: string): array<string> =>
  text->String.match(/\S+\s*|\s+/g)->Option.getOr([])->Array.filterMap(token => token)

// One side's change to a text: the words of the original it replaces, and
// the words it puts there.
type change = {start: int, stop: int, words: array<string>}

let change = (original: array<string>, side: array<string>) => {
  let size = Math.Int.min(original->Array.length, side->Array.length)
  let same = (a, b) => original->Array.get(a) == side->Array.get(b)
  let prefix = ref(0)
  while prefix.contents < size && same(prefix.contents, prefix.contents) {
    prefix := prefix.contents + 1
  }
  let suffix = ref(0)
  while (
    suffix.contents < size - prefix.contents &&
      same(
        original->Array.length - 1 - suffix.contents,
        side->Array.length - 1 - suffix.contents,
      )
  ) {
    suffix := suffix.contents + 1
  }
  {
    start: prefix.contents,
    stop: original->Array.length - suffix.contents,
    words: side->Array.slice(~start=prefix.contents, ~end=side->Array.length - suffix.contents),
  }
}

// A text merges by its words. Two changes that do not overlap both land,
// and overlapping changes conflict. Two insertions at one place land the
// person's first.
let text = (~original: string, ~local: string, ~remote: string): merged<string> =>
  switch whole(~original, ~local, ~remote) {
  | Merged(text) => Merged(text)
  | Conflict =>
    let was = tokens(original)
    let mine = change(was, tokens(local))
    let theirs = change(was, tokens(remote))
    if mine.start < theirs.stop && theirs.start < mine.stop {
      Conflict
    } else {
      let (first, second) =
        (theirs.start, theirs.stop) < (mine.start, mine.stop) ? (theirs, mine) : (mine, theirs)
      Merged(
        Array.concatMany(
          was->Array.slice(~start=0, ~end=first.start),
          [
            first.words,
            was->Array.slice(~start=first.stop, ~end=second.start),
            second.words,
            was->Array.slice(~start=second.stop),
          ],
        )->Array.join(""),
      )
    }
  }

// The merge of one entry that both sides changed: the row of a block, an
// atom, and the row of a use.
type entries = {
  text: (~original: string, ~local: string, ~remote: string) => merged<string>,
  atom: (
    ~original: Section.atom,
    ~local: Section.atom,
    ~remote: Section.atom,
  ) => merged<Section.atom>,
  use: (~original: string, ~local: string, ~remote: string) => merged<string>,
}

// With no rule to read an atom, an atom and a use merge whole.
let plain: entries = {text, atom: whole, use: whole}

// What becomes of an entry that one side changed and the other removed.
type edited = Kept | Removed

// The one choice: the change stays, whichever side made it.
let editedAndRemoved = Kept

let keyed = (
  ~base: array<'entry>,
  ~local: array<'entry>,
  ~remote: array<'entry>,
  ~key: 'entry => string,
  ~merge: (~original: 'entry, ~local: 'entry, ~remote: 'entry) => merged<'entry>,
) => {
  let find = (entries, id) => entries->Array.find(entry => key(entry) == id)
  let survives = editedAndRemoved == Kept
  let out = remote->Array.filterMap(theirs =>
    switch (find(base, key(theirs)), find(local, key(theirs))) {
    | (Some(was), Some(mine)) =>
      if mine == was || mine == theirs {
        Some(theirs)
      } else if theirs == was {
        Some(mine)
      } else {
        switch merge(~original=was, ~local=mine, ~remote=theirs) {
        | Merged(entry) => Some(entry)
        | Conflict => Some(mine)
        }
      }
    | (Some(was), None) => theirs != was && survives ? Some(theirs) : None
    | (None, Some(mine)) => Some(mine)
    | (None, None) => Some(theirs)
    }
  )
  local->Array.forEachWithIndex((mine, index) =>
    if find(remote, key(mine)) == None {
      let stays = switch find(base, key(mine)) {
      | None => true
      | Some(was) => mine != was && survives
      }
      if stays {
        let rec after = at =>
          switch local->Array.get(at) {
          | None => 0
          | Some(previous) =>
            switch out->Array.findIndex(other => key(other) == key(previous)) {
            | -1 => after(at - 1)
            | found => found + 1
            }
          }
        out->Array.splice(~start=after(index - 1), ~remove=0, ~insert=[mine])
      }
    }
  )
  out
}

let section = (
  ~base: Section.t,
  ~local: Section.t,
  ~remote: Section.t,
  ~entries: entries=plain,
): Section.t => {
  let row = (merge, ~original as (_, original), ~local as (key, local), ~remote as (_, remote)) =>
    switch merge(~original, ~local, ~remote) {
    | Merged(row) => Merged((key, row))
    | Conflict => Conflict
    }
  {
    id: remote.id,
    blocks: keyed(
      ~base=base.blocks,
      ~local=local.blocks,
      ~remote=remote.blocks,
      ~key=((id, _)) => id,
      ~merge=row(entries.text, ...),
    ),
    atoms: keyed(
      ~base=base.atoms,
      ~local=local.atoms,
      ~remote=remote.atoms,
      ~key=(atom: Section.atom) => atom.id,
      ~merge=entries.atom,
    )->Array.toSorted((a, b) => String.compare(a.id, b.id)),
    uses: keyed(
      ~base=base.uses,
      ~local=local.uses,
      ~remote=remote.uses,
      ~key=((key, _)) => key,
      ~merge=row(entries.use, ...),
    ),
  }
}
