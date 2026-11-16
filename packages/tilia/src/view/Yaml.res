// The encoder of a frontmatter written as YAML, on the `yaml` package. A
// write changes only the bytes of a value that differs, so a comment, the
// order of the keys and the spaces stay.

open Editor

type document
@module("yaml") external parseDocument: string => document = "parseDocument"
@module("yaml") external stringify: (JSON.t, {"singleQuote": bool}) => string = "stringify"

let reads: (string => document, string) => option<JSON.t> = %raw(`(parse, text) => {
  const doc = parse(text)
  return doc.errors.length ? undefined : doc.toJS()
}`)

// Each node of a document has a range in its source: its start, the end of
// its value, and the end of the node with its comment. A changed scalar
// takes the place of its value alone. A value with no scalar spelling on
// one line, such as a list, takes the place of its key and its value.
let writes: (string => document, JSON.t => string, JSON.t, string) => string = %raw(`(parse, stringify, value, over) => {
  const spell = json => stringify(json).replace(/\n$/, "")
  const doc = parse(over)
  const items = doc.contents && doc.contents.items
  if (doc.errors.length || !items || value === null || typeof value !== "object" || Array.isArray(value)) {
    return spell(value)
  }
  const old = doc.toJS()
  const same = (a, b) => JSON.stringify(a) === JSON.stringify(b)
  const edits = []
  const held = new Set()
  items.forEach((pair, index) => {
    const key = pair.key && pair.key.value
    if (typeof key !== "string" || !pair.key.range) return
    held.add(key)
    const start = pair.key.range[0]
    if (!(key in value)) {
      const next = items[index + 1]
      const end = next && next.key && next.key.range ? next.key.range[0] : over.length
      edits.push([start, end, ""])
    } else if (!same(old[key], value[key])) {
      const range = pair.value && pair.value.range
      const one = spell(value[key])
      const scalar = value[key] === null || typeof value[key] !== "object"
      if (range && range[1] > range[0] && scalar && !one.includes("\n") && pair.value.items === undefined) {
        edits.push([range[0], range[1], one])
      } else {
        edits.push([start, range ? Math.max(range[1], pair.key.range[1]) : pair.key.range[1], spell({[key]: value[key]})])
      }
    }
  })
  let text = over
  edits.reverse().forEach(([start, end, put]) => {
    text = text.slice(0, start) + put + text.slice(end)
  })
  text = text.replace(/\n+$/, "")
  Object.keys(value).forEach(key => {
    if (!held.has(key)) text += (text === "" ? "" : "\n") + spell({[key]: value[key]})
  })
  return text
}`)

let encoder: Frontmatter.encoder = {
  read: text => reads(parseDocument, text),
  // A text that needs quotes takes single ones, which hold no escape.
  write: (value, ~over) =>
    writes(parseDocument, json => stringify(json, {"singleQuote": true}), value, over),
}
