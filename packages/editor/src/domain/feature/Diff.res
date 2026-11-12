// How two texts differ: the characters they share at each end, and the
// words they share in order.

// The characters two strings share at their start, at most `max`.
let commonPrefix = (a: string, b: string, ~max) => {
  let n = ref(0)
  let limit = Math.Int.min(max, Math.Int.min(a->String.length, b->String.length))
  while n.contents < limit && a->String.charAt(n.contents) == b->String.charAt(n.contents) {
    n := n.contents + 1
  }
  n.contents
}

// The characters two strings share at their end, at most `max`.
let commonSuffix = (a: string, b: string, ~max) => {
  let n = ref(0)
  let la = a->String.length
  let lb = b->String.length
  let limit = Math.Int.min(max, Math.Int.min(la, lb))
  while (
    n.contents < limit &&
      a->String.charAt(la - 1 - n.contents) == b->String.charAt(lb - 1 - n.contents)
  ) {
    n := n.contents + 1
  }
  n.contents
}

let words = (text: string) =>
  text->String.splitByRegExp(/\s+/)->Array.filterMap(word => word)->Array.filter(word => word != "")

// A longest common subsequence of two arrays, as pairs of indices in order.
let longest = (a: array<string>, b: array<string>): array<(int, int)> => {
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
  let pairs = []
  let i = ref(0)
  let j = ref(0)
  while i.contents < rows && j.contents < columns {
    if a->Array.getUnsafe(i.contents) == b->Array.getUnsafe(j.contents) {
      pairs->Array.push((i.contents, j.contents))
      i := i.contents + 1
      j := j.contents + 1
    } else if cell(i.contents + 1, j.contents) >= cell(i.contents, j.contents + 1) {
      i := i.contents + 1
    } else {
      j := j.contents + 1
    }
  }
  pairs
}
