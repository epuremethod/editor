// The form of a block, read off the front of its markdown line and written
// back there: hashes for a heading, a dash for an item, a dash and a box
// for a task, two colons for a display, three colons and a kind for a
// callout's start, a fence around a code block, three dashes alone for a
// rule, nothing for prose. A line that must start with a literal prefix
// escapes it.

let prefix = /^(#{1,3}) |^- |^:: /

// The box of a task, after its dash: `[ ]` or `[x]`, then a space or the
// end of the line, as GitHub reads it.
let box = /^\[([ xX])\](?: |$)/

// The row of a rule.
let rule = "---"

let read = (line: string): (Doc.form, string) =>
  switch Callout.read(line)->Option.orElse(Code.read(line))->Option.orElse(Table.read(line)) {
  | Some(read) => read
  | None =>
    switch prefix->RegExp.exec(line) {
    | Some(found) =>
      let whole = found->RegExp.Result.fullMatch
      let rest = line->String.slice(~start=whole->String.length)
      switch found->RegExp.Result.matches->Array.getUnsafe(0) {
      | Some(hashes) => (Heading(hashes->String.length), rest)
      | None if whole == ":: " => (Display, rest)
      | None =>
        switch box->RegExp.exec(rest) {
        | Some(found) =>
          let done = found->RegExp.Result.matches->Array.getUnsafe(0) != Some(" ")
          (Task(done), rest->String.slice(~start=found->RegExp.Result.fullMatch->String.length))
        | None => (Item, rest)
        }
      }
    | None if line == rule => (Rule, "")
    | None => (Paragraph, line)
    }
  }

let lead = (form: Doc.form) =>
  switch form {
  | Paragraph => ""
  | Heading(level) => "#"->String.repeat(level) ++ " "
  | Item => "- "
  | Task(done) => done ? "- [x] " : "- [ ] "
  | Display => ":: "
  | Callout(_) => "::: "
  | Code({fence}) => fence
  | Table(_) | Row => ""
  | Rule => rule
  }

// The line for a block: its prefix, then its text, with a backslash before
// a start that would otherwise read as a prefix. `#hashtag` and `-x` need
// none, since a prefix ends with a space. Three colons at the start are
// escaped whatever follows them, and so are three backticks or three
// tildes. A callout's start writes its own line, and a code block its
// fence. A paragraph that starts with a bar is no row of a table, a
// paragraph that starts with three dashes is no rule, and an item that
// starts with a box is no task.
let write = (form: Doc.form, text: string) =>
  switch form {
  | Callout(callout) => Callout.writeText(callout, text)
  | Code(code) => Code.write(code, text)
  | _ =>
    let literal =
      prefix->RegExp.test(text) ||
      text->String.startsWith(":::") ||
      Code.opens(text) != None ||
      (form == Paragraph && (text->String.startsWith("|") || text->String.startsWith(rule))) ||
      (form == Item && box->RegExp.test(text))
    lead(form) ++ (literal ? "\\" : "") ++ text
  }
