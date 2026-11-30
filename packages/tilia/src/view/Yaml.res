// The encoder of a frontmatter written as YAML, on the `yaml` package. A
// write changes only the bytes of a value that differs, so a comment, the
// order of the keys and the spaces stay.

open Editor

type document
@module("yaml") external parseDocument: string => document = "parseDocument"
type style = {
  singleQuote: bool,
  collectionStyle?: [#flow],
  flowCollectionPadding?: bool,
}
@module("yaml") external stringify: (JSON.t, style) => string = "stringify"

let reads: (string => document, string) => option<JSON.t> = %raw(`(parse, text) => {
  const doc = parse(text)
  return doc.errors.length ? undefined : doc.toJS()
}`)

// Each node of a document has a range in its source: its start, the end of
// its value, and the end of the node with its comment. A changed scalar
// takes the place of its value alone, and so does a changed scalar item of
// a list that keeps its number of items. A list between brackets that adds
// or removes an item is written again between brackets. Any other value
// with no scalar spelling on one line takes the place of its key and its
// value.
let writes: (
  string => document,
  (JSON.t, bool) => string,
  JSON.t,
  string,
) => string = %raw(`(parse, stringify, value, over) => {
  const spell = json => stringify(json, false).replace(/\n$/, "")
  const flow = json => stringify(json, true).replace(/\n$/, "")
  const isScalar = json => json === null || typeof json !== "object"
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
      const nodes = pair.value && pair.value.items
      const list = Array.isArray(old[key]) && Array.isArray(value[key]) && nodes
      if (list && old[key].length === value[key].length && nodes.every((node, at) =>
        same(old[key][at], value[key][at]) ||
        (node.range && isScalar(value[key][at]) && !spell(value[key][at]).includes("\n")))) {
        nodes.forEach((node, at) => {
          if (same(old[key][at], value[key][at])) return
          const one = pair.value.flow ? flow([value[key][at]]).slice(1, -1) : spell(value[key][at])
          edits.push([node.range[0], node.range[1], one])
        })
        return
      }
      if (list && pair.value.flow && range) {
        edits.push([range[0], range[1], flow(value[key])])
        return
      }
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
    writes(
      parseDocument,
      (json, flow) =>
        stringify(
          json,
          flow
            ? {singleQuote: true, collectionStyle: #flow, flowCollectionPadding: false}
            : {singleQuote: true},
        ),
      value,
      over,
    ),
}
