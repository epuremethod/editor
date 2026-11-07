// The start line of a callout, as minidoc writes it:
// `::: note "Anna" 2026-11-07 <url> #name annexe`. The kind is a word, the
// author is in double quotes, the date runs up to a source or a name, and
// the rest is kept as written. An empty author or date writes nothing. In
// the model the start's text is the author, a newline, and the date.

let line = /^::: ([A-Za-z][A-Za-z0-9_-]*)(?: (.*))?$/

let separator = "\n"

type parts = {author: string, date: string}

let parts = (text: string): parts =>
  switch text->String.indexOf(separator) {
  | -1 => {author: text, date: ""}
  | at => {
      author: text->String.slice(~start=0, ~end=at),
      date: text->String.slice(~start=at + 1),
    }
  }

let quote = (author: string) =>
  author->String.replaceRegExp(/\\/g, "\\\\")->String.replaceRegExp(/"/g, "\\\"")

// The author between double quotes at the start of `tail`, and what follows
// it, when `tail` opens with a quote.
let quoted = (tail: string): option<(string, string)> =>
  if tail->String.startsWith("\"") {
    let length = tail->String.length
    let rec scan = (at, out) =>
      if at >= length {
        None
      } else {
        switch tail->String.charAt(at) {
        | "\\" if at + 1 < length => scan(at + 2, out ++ tail->String.charAt(at + 1))
        | "\"" => Some((out, tail->String.slice(~start=at + 1)->String.trimStart))
        | c => scan(at + 1, out ++ c)
        }
      }
    scan(1, "")
  } else {
    None
  }

// The start of the rest: a source in angle brackets or a name after a hash,
// at the start of `tail` or after a space.
let restAt = (tail: string) =>
  switch /(^| )[<#]/->RegExp.exec(tail) {
  | Some(found) =>
    let at = found->RegExp.Result.index
    tail->String.charAt(at) == " " ? at + 1 : at
  | None => tail->String.length
  }

// A start line read into its form and its text. The text keeps whatever
// the author and the date hold, markers of the notation included.
let read = (source: string): option<(Doc.form, string)> =>
  line
  ->RegExp.exec(source)
  ->Option.map(found => {
    let matches = found->RegExp.Result.matches
    let kind = matches->Array.getUnsafe(0)->Option.getOr("")
    let tail = matches->Array.get(1)->Option.flatMap(x => x)->Option.getOr("")
    let (author, tail) = quoted(tail)->Option.getOr(("", tail))
    let at = restAt(tail)
    let date = tail->String.slice(~start=0, ~end=at)->String.trimEnd
    let rest = tail->String.slice(~start=at)->String.trim
    (Doc.Callout({kind, rest}), author ++ separator ++ date)
  })

// The start line. `author` and `date` are written as given: the notation
// passes them with its markers in, the port without. A field shows when it
// holds anything, a marker included.
let write = ({kind, rest}: Doc.callout, ~author: string, ~date: string) =>
  `::: ${kind}` ++
  (author == "" ? "" : ` "${author}"`) ++
  (date == "" ? "" : ` ${date}`) ++ (rest == "" ? "" : ` ${rest}`)

// The port's start line, from the model's text.
let writeText = (callout: Doc.callout, text: string) => {
  let {author, date} = parts(text)
  write(callout, ~author=quote(author), ~date)
}
