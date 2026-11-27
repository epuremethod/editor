// Makes the fonts of Written, once, from their sources. From packages/pen:
//
//   node written/glyphs.mjs
//     writes src/written/hershey.json and src/written/latinModern.json.
//   node written/glyphs.mjs --otf <font.otf> --name <name> --out <font.json>
//     writes a fill font from an OpenType or TrueType font: an app may
//     make its own font this way.
//
// A font file has its kind, its name, the height of a capital in its units,
// and its signs, each with its advance `w`. A sign stands on the base at
// y = 0, and y goes up.
//
// - A line font ("line") draws each sign with lines, one for a stroke of the
//   pen: `l` holds them, each as x, y, x, y… Its unit is the height of a
//   capital. Hershey is one, from hershey/ (see hershey/README.md).
// - A fill font ("fill") fills each sign: `d` is its outline, an SVG
//   path of M, L, Q, C and Z, in the font's own units. `kerning` holds the
//   pairs that the font moves closer or apart. Latin Modern Roman is one,
//   from latin-modern/ (GUST Font License: see
//   latin-modern/GUST-FONT-LICENSE.txt).

import fs from "node:fs"
import path from "node:path"
import { parseArgs } from "node:util"
import opentype from "opentype.js"

const here = import.meta.dirname
const fonts = path.join(here, "../src/written")

const writes = (file, font) => {
  const { signs, ...rest } = font
  fs.writeFileSync(
    file,
    "{\n" +
      Object.entries(rest)
        .map(([key, value]) => `${JSON.stringify(key)}: ${JSON.stringify(value)},\n`)
        .join("") +
      `"signs": {\n${Object.keys(signs)
        .sort()
        .map(sign => `${JSON.stringify(sign)}: ${JSON.stringify(signs[sign])}`)
        .join(",\n")}\n}\n}\n`,
  )
}

// The fill fonts.

const range = (from, to) => Array.from({ length: to - from + 1 }, (_, k) => String.fromCodePoint(from + k))
const textSigns = [
  ...range(0x20, 0x7e),
  ...range(0xa0, 0xff),
  ...range(0x100, 0x17f),
  ...range(0x391, 0x3a9),
  ...range(0x3b1, 0x3c9),
  ..."‐‑–—‘’‚“”„‹›…•†‡‰€−√∞←↑→↓‖™",
]

const fill = (file, name) => {
  const font = opentype.parse(fs.readFileSync(file).buffer)
  const round = value => Math.round(value * 10) / 10
  const pathOf = glyph =>
    glyph.path.commands
      .map(command => {
        const at = (...names) => names.map(name => round(command[name])).join(" ")
        switch (command.type) {
          case "M":
            return `M${at("x", "y")}`
          case "L":
            return `L${at("x", "y")}`
          case "Q":
            return `Q${at("x1", "y1", "x", "y")}`
          case "C":
            return `C${at("x1", "y1", "x2", "y2", "x", "y")}`
          default:
            return "Z"
        }
      })
      .join("")
  const signs = {}
  for (const sign of textSigns) {
    const glyph = font.charToGlyph(sign)
    if (glyph.index !== 0) signs[sign] = { w: round(glyph.advanceWidth), d: pathOf(glyph) }
  }
  const kerning = {}
  for (const left of Object.keys(signs)) {
    for (const right of Object.keys(signs)) {
      const value = font.getKerningValue(font.charToGlyph(left), font.charToGlyph(right))
      if (value) kerning[left + right] = value
    }
  }
  const capital = font.tables.os2?.sCapHeight || font.charToGlyph("H").getBoundingBox().y2
  return { kind: "fill", name, capital, kerning, signs }
}

// The line font, Hershey.

const hershey = () => {
  const source = name => path.join(here, "hershey", name)
  const glyphs = {}
  const keep = (sign, w, lines) => {
    glyphs[sign] = { w, lines: lines.filter(line => line.length > 0) }
  }
  const copy = sign => {
    const from = glyphs[sign]
    if (!from) throw new Error(`No drawing of ${sign} to copy`)
    return { w: from.w, lines: from.lines.map(line => line.map(([x, y]) => [x, y])) }
  }
  const box = lines => {
    const all = lines.flat()
    return {
      left: Math.min(...all.map(([x]) => x)),
      right: Math.max(...all.map(([x]) => x)),
      bottom: Math.min(...all.map(([, y]) => y)),
      top: Math.max(...all.map(([, y]) => y)),
    }
  }

  // The letters: an SVG font of 662 units for a capital, y up.

  const cap = 662
  const cubic = (p0, c1, c2, p3, steps = 6) =>
    Array.from({ length: steps }, (_, k) => {
      const t = (k + 1) / steps
      const u = 1 - t
      return [0, 1].map(
        i => u * u * u * p0[i] + 3 * u * u * t * c1[i] + 3 * u * t * t * c2[i] + t * t * t * p3[i],
      )
    })

  const linesOfPath = d => {
    const tokens = d.match(/[MLCZ]|-?\d*\.?\d+(?:e-?\d+)?/gi) ?? []
    const lines = []
    let line = []
    let command = "M"
    let at = 0
    const number = () => Number(tokens[at++])
    while (at < tokens.length) {
      if (/[MLCZ]/i.test(tokens[at])) command = tokens[at++].toUpperCase()
      if (command === "Z") continue
      if (command === "M") {
        if (line.length) lines.push(line)
        line = [[number(), number()]]
        command = "L"
      } else if (command === "L") {
        line.push([number(), number()])
      } else {
        const c1 = [number(), number()]
        const c2 = [number(), number()]
        const p3 = [number(), number()]
        line.push(...cubic(line.at(-1), c1, c2, p3))
      }
    }
    if (line.length) lines.push(line)
    return lines
  }

  const entity = text =>
    text
      .replace(/&#x([0-9a-f]+);/gi, (_, hex) => String.fromCodePoint(parseInt(hex, 16)))
      .replace(/&amp;/g, "&")
      .replace(/&apos;/g, "'")
      .replace(/&quot;/g, '"')
      .replace(/&lt;/g, "<")
      .replace(/&gt;/g, ">")

  const font = fs.readFileSync(source("HersheySans1.svg"), "utf8")
  for (const [, attributes] of font.matchAll(/<glyph ([^>]*)\/>/g)) {
    const unicode = attributes.match(/unicode="([^"]*)"/)
    if (!unicode) continue
    const advance = attributes.match(/horiz-adv-x="([^"]*)"/)
    const d = attributes.match(/ d="([^"]*)"/)
    const lines = d ? linesOfPath(d[1]) : []
    keep(
      entity(unicode[1]),
      Number(advance ? advance[1] : 378) / cap,
      lines.map(line => line.map(([x, y]) => [x / cap, y / cap])),
    )
  }

  // The Hershey sets: 21 units for a capital, y down, the base at 9. A set
  // has one sign for each character from the space on.

  const jhf = name =>
    fs
      .readFileSync(source(name), "latin1")
      .split("\n")
      .filter(line => line.length > 8)
      .map(line => {
        const count = parseInt(line.slice(5, 8))
        const data = line.slice(8)
        const value = at => data.charCodeAt(at) - 82
        const left = value(0)
        const right = value(1)
        const lines = []
        let current = []
        for (let k = 1; k < count; k++) {
          if (data[2 * k] === " " && data[2 * k + 1] === "R") {
            lines.push(current)
            current = []
          } else {
            current.push([(value(2 * k) - left) / 21, (9 - value(2 * k + 1)) / 21])
          }
        }
        lines.push(current)
        return { w: (right - left) / 21, lines }
      })

  const takes = (set, table) => {
    const signs = jhf(set)
    for (const [from, sign] of Object.entries(table)) {
      const one = signs[from.charCodeAt(0) - 32]
      keep(sign, one.w, one.lines)
    }
  }

  takes("greek.jhf", {
    A: "Α", B: "Β", C: "Χ", D: "Δ", E: "Ε", F: "Φ", G: "Γ", H: "Η", I: "Ι", K: "Κ", L: "Λ", M: "Μ",
    N: "Ν", O: "Ο", P: "Π", Q: "Θ", R: "Ρ", S: "Σ", T: "Τ", U: "Υ", W: "Ω", X: "Ξ", Y: "Ψ", Z: "Ζ",
    a: "α", b: "β", c: "χ", d: "δ", e: "ε", f: "φ", g: "γ", h: "η", i: "ι", k: "κ", l: "λ", m: "μ",
    n: "ν", o: "ο", p: "π", q: "ϑ", r: "ρ", s: "σ", t: "τ", u: "υ", w: "ω", x: "ξ", y: "ψ", z: "ζ",
  })

  takes("mathlow.jhf", {
    "!": "±", '"': "∓", "#": "×", $: "⋅", "&": "≤", "'": "≥", "-": "−", "?": "≠", "@": "≡",
    "^": "∝", _: "∞", d: "⊂", e: "∪", f: "⊃", g: "∩", h: "∈", i: "→", j: "↑", k: "←", l: "↓",
    m: "∂", v: "∃", w: "ℵ", x: "÷", y: "‖", z: "⊥", "|": "∠", "~": "∴",
  })

  // The signs made from another sign.

  const changed = (sign, from, change, w) => {
    const one = copy(from)
    keep(sign, w ?? one.w, one.lines.map(line => line.map(change)))
  }
  const flipped = ([x, y]) => [x, 1 - y]
  const same = point => point

  changed("∀", "Α", flipped)
  changed("∇", "Δ", flipped)
  changed("∨", "Λ", flipped)
  changed("∧", "Λ", same)
  changed("∑", "Σ", same)
  changed("∏", "Π", same)
  changed("·", "⋅", same)
  changed("∣", "|", same)
  changed("∖", "\\", same)
  changed("⋃", "∪", same)
  changed("⋂", "∩", same)
  {
    const { w } = glyphs["∈"]
    changed("∋", "∈", ([x, y]) => [w - x, y])
  }
  {
    // θ is a narrow Θ: Hershey's own small theta is the script form, ϑ.
    const { w } = glyphs["Θ"]
    changed("θ", "Θ", ([x, y]) => [x * 0.72, y], w * 0.72)
  }

  const added = (sign, from, more) => {
    const one = copy(from)
    const lines = more(box(one.lines), one)
    keep(sign, one.w, [...one.lines, ...lines])
  }
  added("⊆", "⊂", ({ left, right, bottom }) => [[[left, bottom - 0.16], [right, bottom - 0.16]]])
  added("⊇", "⊃", ({ left, right, bottom }) => [[[left, bottom - 0.16], [right, bottom - 0.16]]])
  added("∉", "∈", ({ left, right, bottom, top }) => [[[left + 0.1, bottom - 0.15], [right - 0.1, top + 0.15]]])
  added("∄", "∃", ({ left, right, bottom, top }) => [[[left, bottom - 0.1], [right, top + 0.1]]])
  added("⊄", "⊂", ({ left, right, bottom, top }) => [[[left + 0.1, bottom - 0.15], [right - 0.1, top + 0.15]]])

  // The letters with a double line.
  added("ℝ", "R", ({ left }) => [[[left + 0.13, 0], [left + 0.13, 1]]])
  added("ℕ", "N", ({ left }) => [[[left + 0.13, 0.25], [left + 0.13, 1]]])
  added("ℙ", "P", ({ left }) => [[[left + 0.13, 0], [left + 0.13, 1]]])
  added("ℤ", "Z", ({ left, right }) => [[[right - 0.14, 1], [left, 0.14]]])
  added("ℚ", "Q", ({ left }) => [[[left + 0.16, 0.14], [left + 0.16, 0.86]]])
  added("ℂ", "C", ({ left }) => [[[left + 0.16, 0.14], [left + 0.16, 0.86]]])

  // Two letters in one.
  const joined = (sign, a, b, close) => {
    const first = copy(a)
    const second = copy(b)
    const step = first.w * close
    keep(sign, step + second.w, [...first.lines, ...second.lines.map(line => line.map(([x, y]) => [x + step, y]))])
  }
  joined("œ", "o", "e", 0.82)
  joined("Œ", "O", "E", 0.8)

  // The signs drawn here.

  const curve = (...points) => {
    // Cubic pieces: a start, then two controls and an end for each piece.
    const line = [points[0]]
    for (let k = 1; k + 2 < points.length; k += 3) {
      line.push(...cubic(line.at(-1), points[k], points[k + 1], points[k + 2], 8))
    }
    return line
  }
  const wave = (y, from = 0.1, to = 0.9) =>
    Array.from({ length: 17 }, (_, k) => {
      const t = k / 16
      return [from + (to - from) * t, y + 0.075 * Math.sin(2 * Math.PI * t)]
    })
  const oval = (cx, cy, rx, ry, steps = 24) =>
    Array.from({ length: steps + 1 }, (_, k) => {
      const angle = (2 * Math.PI * k) / steps
      return [cx + rx * Math.cos(angle), cy + ry * Math.sin(angle)]
    })
  const dot = (x, y) => oval(x, y, 0.025, 0.025, 6)
  const axis = 0.43

  keep("′", 0.3, [[[0.08, 0.72], [0.2, 1.05]]])
  keep("″", 0.45, [[[0.08, 0.72], [0.2, 1.05]], [[0.23, 0.72], [0.35, 1.05]]])
  keep("⇒", 1.3, [
    [[0.1, axis + 0.09], [1.02, axis + 0.09]],
    [[0.1, axis - 0.09], [1.02, axis - 0.09]],
    [[0.88, axis + 0.27], [1.16, axis], [0.88, axis - 0.27]],
  ])
  keep("⇐", 1.3, [
    [[0.28, axis + 0.09], [1.2, axis + 0.09]],
    [[0.28, axis - 0.09], [1.2, axis - 0.09]],
    [[0.42, axis + 0.27], [0.14, axis], [0.42, axis - 0.27]],
  ])
  keep("⇔", 1.4, [
    [[0.3, axis + 0.09], [1.1, axis + 0.09]],
    [[0.3, axis - 0.09], [1.1, axis - 0.09]],
    [[0.42, axis + 0.27], [0.14, axis], [0.42, axis - 0.27]],
    [[0.98, axis + 0.27], [1.26, axis], [0.98, axis - 0.27]],
  ])
  keep("↦", 1.25, [
    [[0.1, axis], [1.1, axis]],
    [[0.9, axis + 0.18], [1.1, axis], [0.9, axis - 0.18]],
    [[0.1, axis + 0.16], [0.1, axis - 0.16]],
  ])
  keep("↔", 1.3, [
    [[0.12, axis], [1.18, axis]],
    [[0.32, axis + 0.18], [0.12, axis], [0.32, axis - 0.18]],
    [[0.98, axis + 0.18], [1.18, axis], [0.98, axis - 0.18]],
  ])
  keep("∅", 0.9, [oval(0.45, 0.5, 0.3, 0.45), [[0.14, -0.06], [0.76, 1.06]]])
  keep("∘", 0.6, [oval(0.3, axis, 0.13, 0.13, 16)])
  keep("°", 0.5, [oval(0.25, 0.86, 0.12, 0.12, 16)])
  keep("∼", 1, [wave(axis)])
  keep("≈", 1, [wave(axis + 0.11), wave(axis - 0.11)])
  keep("≃", 1, [wave(axis + 0.12), [[0.1, axis - 0.1], [0.9, axis - 0.1]]])
  keep("≅", 1, [wave(axis + 0.2), [[0.1, axis], [0.9, axis]], [[0.1, axis - 0.16], [0.9, axis - 0.16]]])
  keep("¬", 0.9, [[[0.1, axis + 0.05], [0.8, axis + 0.05], [0.8, axis - 0.2]]])
  keep("⟨", 0.5, [[[0.4, 1.1], [0.1, axis], [0.4, -0.25]]])
  keep("⟩", 0.5, [[[0.1, 1.1], [0.4, axis], [0.1, -0.25]]])
  keep("√", 0.75, [[[0, 0.45], [0.12, 0.52], [0.34, -0.05], [0.75, 1.1]]])
  keep("∫", 0.7, [
    curve([0.02, -0.2], [0.1, -0.34], [0.26, -0.3], [0.3, -0.05], [0.36, 0.3], [0.34, 0.72], [0.4, 1.05], [0.45, 1.3], [0.6, 1.34], [0.68, 1.2]),
  ])
  {
    const integral = copy("∫")
    keep("∮", 0.7, [...integral.lines, oval(0.35, 0.5, 0.2, 0.2, 16)])
  }
  keep("…", 1, [dot(0.18, 0.03), dot(0.5, 0.03), dot(0.82, 0.03)])
  keep("⋯", 1, [dot(0.18, axis), dot(0.5, axis), dot(0.82, axis)])
  keep("’", glyphs["'"].w, copy("'").lines)
  keep("∎", 0.8, [[[0.1, 0], [0.7, 0], [0.7, 0.6], [0.1, 0.6], [0.1, 0]]])
  keep("□", 0.8, [[[0.1, 0], [0.7, 0], [0.7, 0.6], [0.1, 0.6], [0.1, 0]]])

  const round = value => Math.round(value * 1000) / 1000
  const signs = {}
  for (const sign of Object.keys(glyphs)) {
    const { w, lines } = glyphs[sign]
    signs[sign] = { w: round(w), l: lines.map(line => line.flatMap(([x, y]) => [round(x), round(y)])) }
  }
  // The letters start after an empty margin: Written takes it off, so a
  // word and a formula stand at the same distance.
  return { kind: "line", name: "Hershey", capital: 1, margin: 0.15, signs }
}

const told = (file, font) => {
  writes(file, font)
  const count = Object.keys(font.signs).length
  console.log(`${path.relative(process.cwd(), file)}: ${font.name}, ${count} signs`)
}

const { values } = parseArgs({ options: { otf: { type: "string" }, name: { type: "string" }, out: { type: "string" } } })
if (values.otf) {
  if (!values.out) throw new Error("--out names the font file to write")
  told(values.out, fill(values.otf, values.name ?? path.basename(values.otf).replace(/\.[^.]*$/, "")))
} else {
  told(path.join(fonts, "hershey.json"), hershey())
  told(
    path.join(fonts, "latinModern.json"),
    fill(path.join(here, "latin-modern", "lmroman10-regular.otf"), "Latin Modern"),
  )
}
