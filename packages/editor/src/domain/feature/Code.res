// A code block as a fence: an opening fence of three or more backticks or
// tildes with the language after it, the lines of the code, and a closing
// fence of the same character, at least as long. In the model the block's
// text is the language, a newline, and the code.

let opening = /^(`{3,}|~{3,})[ \t]*(.*)$/

let closing = /^ {0,3}(`{3,}|~{3,})[ \t]*$/

let separator = "\n"

type parts = {language: string, code: string}

let parts = (text: string): parts =>
  switch text->String.indexOf(separator) {
  | -1 => {language: text, code: ""}
  | at => {
      language: text->String.slice(~start=0, ~end=at),
      code: text->String.slice(~start=at + 1),
    }
  }

// The fence a line opens, and the language after it. A backtick fence
// takes no backtick in its language, as CommonMark reads it.
let opens = (line: string): option<(string, string)> =>
  opening
  ->RegExp.exec(line)
  ->Option.flatMap(found => {
    let matches = found->RegExp.Result.matches
    let fence = matches->Array.getUnsafe(0)->Option.getOr("")
    let language = matches->Array.get(1)->Option.flatMap(x => x)->Option.getOr("")->String.trim
    fence->String.startsWith("`") && language->String.includes("`")
      ? None
      : Some((fence, language))
  })

// The length of the fence a line would close a fence of `char` with, or 0.
let run = (line: string, ~char: string) =>
  switch closing->RegExp.exec(line) {
  | Some(found) =>
    let fence = found->RegExp.Result.matches->Array.getUnsafe(0)->Option.getOr("")
    fence->String.startsWith(char) ? fence->String.length : 0
  | None => 0
  }

let closes = (line: string, ~fence: string) =>
  run(line, ~char=fence->String.charAt(0)) >= fence->String.length

let lines = (code: string) => code == "" ? [] : code->String.split("\n")

// The fence the code is written in: the block's own, or a longer one when
// a line of the code would close it.
let fenceFor = (fence: string, code: string) => {
  let char = fence->String.charAt(0)
  let longest = lines(code)->Array.reduce(0, (longest, line) =>
    Math.Int.max(longest, run(line, ~char))
  )
  longest >= fence->String.length ? char->String.repeat(longest + 1) : fence
}

// A row read into its form and its text. A row with no closing fence runs
// to its end.
let read = (row: string): option<(Doc.form, string)> => {
  let all = row->String.split("\n")
  all
  ->Array.get(0)
  ->Option.flatMap(opens)
  ->Option.map(((fence, language)) => {
    let body = all->Array.slice(~start=1)
    let body = switch body->Array.at(-1) {
    | Some(last) if closes(last, ~fence) => body->Array.slice(~start=0, ~end=-1)
    | _ => body
    }
    (Doc.Code({fence: fence}), language ++ separator ++ body->Array.join("\n"))
  })
}

// The row of a code block, from the model's text.
let write = ({fence}: Doc.code, text: string) => {
  let {language, code} = parts(text)
  let fence = fenceFor(fence, code)
  fence ++ language ++ "\n" ++ (code == "" ? "" : code ++ "\n") ++ fence
}
