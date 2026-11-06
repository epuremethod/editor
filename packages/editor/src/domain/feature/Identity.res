// A section read back from texts that hold no ids, such as a markdown file
// a person or an agent edited. Each text is one block, in order. A block
// takes the id of the base block it was, and a new block takes `mint()`.
// The base is the section as the host last wrote it or read it.

let words = (text: string) =>
  text->String.splitByRegExp(/\s+/)->Array.filterMap(word => word)->Array.filter(word => word != "")

// The length of the longest common subsequence of two arrays.
let common = (a: array<string>, b: array<string>) => {
  let row = Array.make(~length=b->Array.length + 1, 0)
  a->Array.forEach(x => {
    let diagonal = ref(0)
    b->Array.forEachWithIndex((y, j) => {
      let above = row->Array.getUnsafe(j + 1)
      row->Array.setUnsafe(
        j + 1,
        x == y ? diagonal.contents + 1 : Math.Int.max(above, row->Array.getUnsafe(j)),
      )
      diagonal := above
    })
  })
  row->Array.getUnsafe(b->Array.length)
}

// The words two blocks share in order, over the words of the longer one.
let likeness = (a: string, b: string) => {
  let (a, b) = (words(a), words(b))
  let longer = Math.Int.max(a->Array.length, b->Array.length)
  longer == 0 ? 1. : Int.toFloat(common(a, b)) /. Int.toFloat(longer)
}

// A block keeps an id when at least half of the longer block's words stay.
let alike = likeness => likeness >= 0.5

let close = (a: float, b: float) => Math.abs(a -. b) < 1e-9

// The pairs of equal texts, in order, as (base index, text index). A common
// start and end match first. Between them, the texts found once on each
// side are anchors, and the longest run of anchors in the same order
// matches, with the diff run again between anchors. Without an anchor, a
// longest common subsequence matches.
let rec equal = (base: array<string>, texts: array<string>, ~b0, ~b1, ~t0, ~t1, pairs) => {
  let at = (array, index) => array->Array.getUnsafe(index)
  let b0 = ref(b0)
  let t0 = ref(t0)
  while b0.contents < b1 && t0.contents < t1 && at(base, b0.contents) == at(texts, t0.contents) {
    pairs->Array.push((b0.contents, t0.contents))
    b0 := b0.contents + 1
    t0 := t0.contents + 1
  }
  let b1 = ref(b1)
  let t1 = ref(t1)
  let tail = []
  while (
    b1.contents > b0.contents &&
    t1.contents > t0.contents &&
    at(base, b1.contents - 1) == at(texts, t1.contents - 1)
  ) {
    b1 := b1.contents - 1
    t1 := t1.contents - 1
    tail->Array.push((b1.contents, t1.contents))
  }
  let (b0, b1, t0, t1) = (b0.contents, b1.contents, t0.contents, t1.contents)
  if b0 < b1 && t0 < t1 {
    let anchors = unique(base, texts, ~b0, ~b1, ~t0, ~t1)
    switch anchors {
    | [] => longest(base, texts, ~b0, ~b1, ~t0, ~t1, pairs)
    | anchors =>
      let (b, t) = increasing(anchors)->Array.reduce((b0, t0), ((b, t), (bi, ti)) => {
        equal(base, texts, ~b0=b, ~b1=bi, ~t0=t, ~t1=ti, pairs)
        pairs->Array.push((bi, ti))
        (bi + 1, ti + 1)
      })
      equal(base, texts, ~b0=b, ~b1, ~t0=t, ~t1, pairs)
    }
  }
  tail->Array.toReversed->Array.forEach(pair => pairs->Array.push(pair))
}

// The texts found once in each range, as (base index, text index), in base
// order.
and unique = (base, texts, ~b0, ~b1, ~t0, ~t1) => {
  let count = (array, start, stop) => {
    let seen: Map.t<string, (int, int)> = Map.make()
    for index in start to stop - 1 {
      let text = array->Array.getUnsafe(index)
      let (times, first) = seen->Map.get(text)->Option.getOr((0, index))
      seen->Map.set(text, (times + 1, first))
    }
    seen
  }
  let inBase = count(base, b0, b1)
  let inTexts = count(texts, t0, t1)
  inBase
  ->Map.entries
  ->Iterator.toArray
  ->Array.filterMap(((text, (times, bi))) =>
    switch (times, inTexts->Map.get(text)) {
    | (1, Some((1, ti))) => Some((bi, ti))
    | _ => None
    }
  )
  ->Array.toSorted(((a, _), (b, _)) => Int.toFloat(a - b))
}

// The longest run of pairs whose text indices increase, in order.
and increasing = (pairs: array<(int, int)>) => {
  let size = pairs->Array.length
  let length = Array.make(~length=size, 1)
  let previous = Array.make(~length=size, -1)
  for i in 0 to size - 1 {
    for j in 0 to i - 1 {
      let (_, tj) = pairs->Array.getUnsafe(j)
      let (_, ti) = pairs->Array.getUnsafe(i)
      if tj < ti && length->Array.getUnsafe(j) + 1 > length->Array.getUnsafe(i) {
        length->Array.setUnsafe(i, length->Array.getUnsafe(j) + 1)
        previous->Array.setUnsafe(i, j)
      }
    }
  }
  let best = ref(0)
  length->Array.forEachWithIndex((value, index) =>
    if value > length->Array.getUnsafe(best.contents) {
      best := index
    }
  )
  let run = []
  let index = ref(size == 0 ? -1 : best.contents)
  while index.contents >= 0 {
    run->Array.push(pairs->Array.getUnsafe(index.contents))
    index := previous->Array.getUnsafe(index.contents)
  }
  run->Array.toReversed
}

// A longest common subsequence of equal texts in the two ranges.
and longest = (base, texts, ~b0, ~b1, ~t0, ~t1, pairs) => {
  let rows = b1 - b0
  let columns = t1 - t0
  let table = Array.fromInitializer(~length=rows + 1, _ => Array.make(~length=columns + 1, 0))
  let cell = (i, j) => table->Array.getUnsafe(i)->Array.getUnsafe(j)
  for i in rows - 1 downto 0 {
    for j in columns - 1 downto 0 {
      table
      ->Array.getUnsafe(i)
      ->Array.setUnsafe(
        j,
        base->Array.getUnsafe(b0 + i) == texts->Array.getUnsafe(t0 + j)
          ? cell(i + 1, j + 1) + 1
          : Math.Int.max(cell(i + 1, j), cell(i, j + 1)),
      )
    }
  }
  let i = ref(0)
  let j = ref(0)
  while i.contents < rows && j.contents < columns {
    if base->Array.getUnsafe(b0 + i.contents) == texts->Array.getUnsafe(t0 + j.contents) {
      pairs->Array.push((b0 + i.contents, t0 + j.contents))
      i := i.contents + 1
      j := j.contents + 1
    } else if cell(i.contents + 1, j.contents) >= cell(i.contents, j.contents + 1) {
      i := i.contents + 1
    } else {
      j := j.contents + 1
    }
  }
}

// The base blocks and new blocks of one gap, paired in order so that the
// sum of their likeness is the largest. A tie goes to the earlier pair.
let aligned = (base: array<string>, texts: array<string>, gone: array<int>, come: array<int>) => {
  let rows = gone->Array.length
  let columns = come->Array.length
  let like = Array.fromInitializer(~length=rows, i =>
    Array.fromInitializer(~length=columns, j =>
      likeness(
        base->Array.getUnsafe(gone->Array.getUnsafe(i)),
        texts->Array.getUnsafe(come->Array.getUnsafe(j)),
      )
    )
  )
  let likeOf = (i, j) => like->Array.getUnsafe(i)->Array.getUnsafe(j)
  let table = Array.fromInitializer(~length=rows + 1, _ => Array.make(~length=columns + 1, 0.))
  let cell = (i, j) => table->Array.getUnsafe(i)->Array.getUnsafe(j)
  for i in 1 to rows {
    for j in 1 to columns {
      let paired = alike(likeOf(i - 1, j - 1)) ? cell(i - 1, j - 1) +. likeOf(i - 1, j - 1) : 0.
      table
      ->Array.getUnsafe(i)
      ->Array.setUnsafe(j, Math.max(Math.max(cell(i - 1, j), cell(i, j - 1)), paired))
    }
  }
  // Back from the end, a later block is left unpaired whenever that loses
  // nothing, so the earlier pair stands.
  let pairs = []
  let i = ref(rows)
  let j = ref(columns)
  while i.contents > 0 && j.contents > 0 {
    let here = cell(i.contents, j.contents)
    if close(here, cell(i.contents, j.contents - 1)) {
      j := j.contents - 1
    } else if close(here, cell(i.contents - 1, j.contents)) {
      i := i.contents - 1
    } else {
      pairs->Array.push((
        gone->Array.getUnsafe(i.contents - 1),
        come->Array.getUnsafe(j.contents - 1),
      ))
      i := i.contents - 1
      j := j.contents - 1
    }
  }
  pairs
}

let read = (~base: Section.t, texts: array<string>, ~mint: unit => Doc.id): Section.t => {
  let ids = base.blocks->Array.map(((id, _)) => id)
  let before = base.blocks->Array.map(((_, text)) => text)
  let found: array<option<Doc.id>> = texts->Array.map(_ => None)
  let taken = before->Array.map(_ => false)
  let take = ((bi, ti)) => {
    found->Array.setUnsafe(ti, Some(ids->Array.getUnsafe(bi)))
    taken->Array.setUnsafe(bi, true)
  }
  let same = []
  equal(before, texts, ~b0=0, ~b1=before->Array.length, ~t0=0, ~t1=texts->Array.length, same)
  same->Array.forEach(take)
  // The gaps between equal texts, and after the last.
  let ends = same->Array.concat([(before->Array.length, texts->Array.length)])
  ends
  ->Array.reduce((0, 0), ((b, t), (bi, ti)) => {
    let gone = Array.fromInitializer(~length=bi - b, index => b + index)
    let come = Array.fromInitializer(~length=ti - t, index => t + index)
    aligned(before, texts, gone, come)->Array.forEach(take)
    (bi + 1, ti + 1)
  })
  ->ignore
  // Moves: what is left pairs across gaps, the likest first.
  let gone =
    Array.fromInitializer(~length=taken->Array.length, index => index)->Array.filter(index =>
      !(taken->Array.getUnsafe(index))
    )
  let come =
    Array.fromInitializer(~length=found->Array.length, index => index)->Array.filter(index =>
      found->Array.getUnsafe(index) == None
    )
  let candidates = gone->Array.flatMap(bi =>
    come->Array.filterMap(ti => {
      let like = likeness(before->Array.getUnsafe(bi), texts->Array.getUnsafe(ti))
      alike(like) ? Some((like, bi, ti)) : None
    })
  )
  candidates
  ->Array.toSorted(((a, ab, at), (b, bb, bt)) =>
    close(a, b) ? Int.toFloat(at == bt ? ab - bb : at - bt) : b -. a
  )
  ->Array.forEach(((_, bi, ti)) =>
    if !(taken->Array.getUnsafe(bi)) && found->Array.getUnsafe(ti) == None {
      take((bi, ti))
    }
  )
  {
    ...base,
    blocks: texts->Array.mapWithIndex((text, index) =>
      switch found->Array.getUnsafe(index) {
      | Some(id) => (id, text)
      | None => (mint(), text)
      }
    ),
  }
}
