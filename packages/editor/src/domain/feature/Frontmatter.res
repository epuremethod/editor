// The frontmatter of a file: the text between two `---` lines at its top,
// as `Page` keeps it. This knows the fences and no format: an encoder the
// host gives reads the text between them and writes it.

type encoder = {
  /** The text between the fences, as JSON. Nothing when it does not read. */
  read: string => option<JSON.t>,
  /** The new text between the fences. `over` is the text as it was, so an
   * encoder can keep what the value does not say: a comment, an order. */
  write: (JSON.t, ~over: string) => string,
}

let json: encoder = {
  read: text =>
    switch JSON.parseOrThrow(text) {
    | value => Some(value)
    | exception _ => None
    },
  write: (value, ~over as _) => JSON.stringify(value, ~space=2),
}

let fenced = /^---\r?\n([\s\S]*?)\r?\n---[ \t]*(\r?\n|$)/

/** Where the text between the fences starts and ends. */
let between = (front: string): option<(int, int)> =>
  RegExp.exec(fenced, front)->Option.map(_ => {
    let start = front->String.indexOf("\n") + 1
    let rest = front->String.slice(~start)
    let close = switch RegExp.exec(/\r?\n---[ \t]*(\r?\n|$)/, rest) {
    | Some(found) => RegExp.Result.index(found)
    | None => String.length(rest)
    }
    (start, start + close)
  })

/** The value of a frontmatter: a map, or nothing. */
let read = (front: string, encoder: encoder): option<dict<JSON.t>> =>
  between(front)
  ->Option.flatMap(((start, end)) => encoder.read(front->String.slice(~start, ~end)))
  ->Option.flatMap(value =>
    switch value {
    | Object(fields) => Some(fields)
    | _ => None
    }
  )

/** The frontmatter with a new value. A file with none gets its fences and
 * an empty line under them. */
let write = (front: string, encoder: encoder, value: dict<JSON.t>): string =>
  switch between(front) {
  | Some((start, end)) =>
    front->String.slice(~start=0, ~end=start) ++
    encoder.write(Object(value), ~over=front->String.slice(~start, ~end)) ++
    front->String.slice(~start=end)
  | None => "---\n" ++ encoder.write(Object(value), ~over="") ++ "\n---\n\n"
  }
