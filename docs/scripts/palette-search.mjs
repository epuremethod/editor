// Searches the five colors of each palette and writes docs/assets/palettes.js.
//
//   node docs/scripts/palette-search.mjs [seed]
//
// A palette is a goal: bands of hue, a range of lightness and a range of
// strength. The score is the smallest distance between two of its colors.
// Teacher is fixed: two agreed rings, one for each theme, measured here.

import {writeFileSync} from "node:fs"
import {fit, fits, linear, toLab} from "../assets/lanes.js"

const seed = Number(process.argv[2] || 1)
let state = seed >>> 0 || 1
const random = () => {
  state ^= state << 13; state >>>= 0
  state ^= state >>> 17
  state ^= state << 5; state >>>= 0
  return state / 4294967296
}

const CELLS = 5
const ANY = [[0, 360]]
const goal = (name, symbol, hues, l, c) => ({name, symbol, hues: hues || ANY, l, c})
const FAMILIES = [
  {name: "Everyday", symbol: "dot", palettes: [
    {...goal("All colors", "dot", null, [0.45, 0.85], [0.12, 0.3]), fixed: [{l: 0.5056, c: 0.154, h: 37.73}, {l: 0.7093, c: 0.1821, h: 131.97}, {l: 0.7922, c: 0.1021, h: 181.42}, {l: 0.4951, c: 0.2346, h: 266.31}, {l: 0.6272, c: 0.2783, h: 327.31}]},
    {name: "Teacher", symbol: "square", teacher: true},
    goal("Ink", "line", null, [0.12, 0.98], [0, 0.02]),
    goal("Highlighters", "stripes", [[0, 10], [90, 115], [130, 150], [190, 215], [340, 360]], [0.82, 0.95], [0.12, 0.25]),
    goal("Pastel", "ring", null, [0.82, 0.93], [0.04, 0.09]),
    goal("Primary", "triangle", [[20, 35], [95, 110], [140, 160], [255, 275], [320, 345]], [0.5, 0.85], [0.15, 0.3]),
  ]},
  {name: "Bright", symbol: "star", palettes: [
    goal("Fluo", "star", [[20, 40], [100, 150], [190, 210], [330, 360]], [0.8, 0.95], [0.18, 0.37]),
    {...goal("Psychedelic", "spiral", null, [0.6, 0.88], [0.2, 0.37]), cells: [[130, 150], [45, 65], [195, 215], [290, 310], [320, 335]]},
    goal("Candy", "dot", [[0, 20], [190, 210], [280, 320], [340, 360]], [0.75, 0.9], [0.08, 0.18]),
    goal("Pop", "square", null, [0.55, 0.8], [0.2, 0.37]),
    goal("Sunshine", "sun", [[30, 110]], [0.72, 0.95], [0.12, 0.25]),
    goal("Tropical", "flower", [[20, 50], [90, 110], [150, 200], [340, 360]], [0.6, 0.85], [0.14, 0.3]),
  ]},
  {name: "Nature", symbol: "leaf", palettes: [
    goal("Forest", "leaf", [[120, 165]], [0.25, 0.6], [0.05, 0.14]),
    goal("Meadow", "flower", [[85, 140], [300, 340]], [0.6, 0.88], [0.08, 0.18]),
    goal("Sea", "wave", [[190, 250]], [0.35, 0.8], [0.05, 0.14]),
    goal("Desert", "triangle", [[50, 90]], [0.5, 0.88], [0.04, 0.12]),
    goal("Autumn", "dot", [[30, 85]], [0.4, 0.75], [0.1, 0.2]),
    goal("Winter", "star", [[220, 270]], [0.7, 0.96], [0.01, 0.06]),
  ]},
  {name: "City and night", symbol: "square", palettes: [
    goal("City life", "square", [[60, 90], [240, 270]], [0.25, 0.85], [0, 0.02]),
    goal("Concrete", "stripes", [[60, 100]], [0.35, 0.82], [0.005, 0.03]),
    goal("Rain", "drop", [[220, 260]], [0.3, 0.75], [0.02, 0.08]),
    goal("Night", "moon", [[255, 300]], [0.15, 0.42], [0.03, 0.12]),
    goal("Dusk", "ring", [[0, 40], [280, 360]], [0.35, 0.75], [0.06, 0.16]),
    goal("Street lights", "dot", [[20, 35], [55, 95]], [0.6, 0.9], [0.12, 0.2]),
  ]},
  {name: "Earth and skin", symbol: "triangle", palettes: [
    goal("Sepia", "stripes", [[55, 80]], [0.18, 0.92], [0.02, 0.08]),
    goal("Earth", "triangle", [[35, 75]], [0.25, 0.6], [0.04, 0.11]),
    goal("Clay", "square", [[25, 50]], [0.4, 0.7], [0.08, 0.14]),
    goal("Light skin", "ring", [[45, 75]], [0.78, 0.92], [0.03, 0.08]),
    goal("Deep skin", "dot", [[35, 60]], [0.3, 0.6], [0.04, 0.1]),
    goal("Old paper", "line", [[75, 100]], [0.82, 0.95], [0.015, 0.05]),
  ]},
  {name: "Watercolor", symbol: "drop", transparent: true, palettes: [
    goal("Flowers", "flower", [[0, 15], [90, 110], [125, 150], [290, 325], [330, 360]], [0.6, 0.85], [0.1, 0.2]),
    goal("Garden", "leaf", [[85, 100], [110, 160]], [0.55, 0.85], [0.07, 0.16]),
    goal("Sea wash", "wave", [[195, 250]], [0.55, 0.85], [0.06, 0.14]),
    goal("Sunset", "sun", [[15, 70], [340, 360]], [0.55, 0.85], [0.12, 0.22]),
    goal("Sky", "ring", [[225, 265]], [0.7, 0.92], [0.03, 0.1]),
    goal("Sepia wash", "drop", [[55, 80]], [0.4, 0.85], [0.03, 0.08]),
  ]},
]

function evolve(size, score, {population = 50, generations = 800, runs = 2} = {}) {
  let best = null
  for (let run = 0; run < runs; run++) {
    let people = Array.from({length: population}, () => {
      const genome = Array.from({length: size}, random)
      return {genome, value: score(genome)}
    })
    for (let g = 0; g < generations; g++) {
      for (let i = 0; i < population; i++) {
        const pick = () => people[Math.floor(random() * population)].genome
        const [a, b, c] = [pick(), pick(), pick()]
        const forced = Math.floor(random() * size)
        const genome = people[i].genome.map((gene, k) => (k !== forced && random() > 0.85 ? gene : (((a[k] + 0.6 * (b[k] - c[k])) % 1) + 1) % 1))
        const value = score(genome)
        if (value >= people[i].value) people[i] = {genome, value}
      }
    }
    const top = people.reduce((x, y) => (y.value > x.value ? y : x))
    if (!best || top.value > best.value) best = top
  }
  return best
}

const scale = ([lo, hi], u) => lo + (hi - lo) * u
function hueAt(bands, u) {
  const total = bands.reduce((sum, [a, b]) => sum + b - a, 0)
  let left = u * total
  for (const [a, b] of bands) {
    if (left <= b - a) return (a + left) % 360
    left -= b - a
  }
  return bands[0][0]
}

function colorsOf(palette, genome) {
  return Array.from({length: CELLS}, (_, i) => {
    const h = hueAt(palette.cells ? [palette.cells[i]] : palette.hues, genome[i * 3 + 2])
    const l = scale(palette.l, genome[i * 3])
    const wanted = scale(palette.c, genome[i * 3 + 1])
    return {l, c: fit(l, wanted, h), h, wanted}
  })
}

const labOf = c => { const q = toLab(c); return [q.l, q.a, q.b] }
const gap = (p, q) => Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2])
function smallest(labs) {
  let least = 9, sum = 0, n = 0
  for (let i = 0; i < labs.length; i++) for (let j = i + 1; j < labs.length; j++) {
    const d = gap(labs[i], labs[j])
    least = Math.min(least, d)
    sum += d
    n++
  }
  return {least, mean: sum / n}
}

function searchPalette(palette) {
  const score = genome => {
    const colors = colorsOf(palette, genome)
    const {least, mean} = smallest(colors.map(labOf))
    const lost = colors.reduce((sum, c) => sum + Math.max(0, palette.c[0] - c.c), 0)
    return least + 0.1 * mean - 2 * lost
  }
  const colors = colorsOf(palette, evolve(CELLS * 3, score).genome).map(({l, c, h}) => ({l, c, h}))
  return {colors, least: smallest(colors.map(labOf)).least}
}

const VISIONS = {
  protanopia: [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
  deuteranopia: [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.01182, 0.04294, 0.968881]],
  tritanopia: [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.1476], [0.004733, 0.691367, 0.3039]],
}
const unit = v => Math.max(0, Math.min(1, v))
const rgbOf = c => linear(c.l, c.c, c.h).map(unit)
const seen = (rgb, matrix) => (matrix ? matrix.map(row => unit(row[0] * rgb[0] + row[1] * rgb[1] + row[2] * rgb[2])) : rgb)
function labOfRgb([r, g, b]) {
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s]
}
const brightness = rgb => 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]
const fromByte = v => { const s = v / 255; return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4 }
const paperOf = bytes => brightness(bytes.map(fromByte))
const bytesOf = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16))
function colorOfHex(hex) {
  const [l, a, b] = labOfRgb(bytesOf(hex).map(fromByte))
  return {l, c: Math.hypot(a, b), h: ((Math.atan2(b, a) * 180) / Math.PI + 360) % 360}
}
const contrast = (rgb, paper) => (Math.max(brightness(rgb), paper) + 0.05) / (Math.min(brightness(rgb), paper) + 0.05)

// Same order in both themes, so a stroke that remembers its cell follows the theme.
const TEACHER = {
  light: {paper: [0xfb, 0xfa, 0xf7], colors: ["#ff4807", "#882303", "#02a1af", "#272589", "#2e011a"]},
  dark: {paper: [0x17, 0x17, 0x1a], colors: ["#ee846d", "#9e4d0e", "#73ffff", "#565ea3", "#ffe203"]},
}

function teacherRing({paper, colors: hexes}) {
  const rgbs = hexes.map(hex => bytesOf(hex).map(fromByte))
  let least = 9
  for (const matrix of [null, ...Object.values(VISIONS)]) least = Math.min(least, smallest(rgbs.map(rgb => labOfRgb(seen(rgb, matrix)))).least)
  return {colors: hexes.map(colorOfHex), least, contrast: Math.min(...rgbs.map(rgb => contrast(rgb, paperOf(paper))))}
}

const round = c => ({l: +c.l.toFixed(4), c: +c.c.toFixed(4), h: +c.h.toFixed(2)})
const ordered = colors => {
  const grey = Math.max(...colors.map(c => c.c)) < 0.03
  return [...colors].sort(grey ? (a, b) => b.l - a.l : (a, b) => b.c - a.c)
}

const report = []
const output = FAMILIES.map(family => ({
  name: family.name,
  symbol: family.symbol,
  transparent: !!family.transparent,
  palettes: family.palettes.map(palette => {
    if (palette.teacher) {
      const light = teacherRing(TEACHER.light), dark = teacherRing(TEACHER.dark)
      report.push(`${family.name} / ${palette.name}: light ${light.least.toFixed(3)} contrast ${light.contrast.toFixed(2)}, dark ${dark.least.toFixed(3)} contrast ${dark.contrast.toFixed(2)}`)
      return {name: palette.name, symbol: palette.symbol, colors: light.colors.map(round), dark: dark.colors.map(round)}
    }
    // A fixed palette still runs the search, so the next palettes keep their colors.
    const found = searchPalette(palette)
    const colors = palette.fixed || found.colors
    const least = smallest(colors.map(labOf)).least
    report.push(`${family.name} / ${palette.name}: ${least.toFixed(3)}`)
    return {name: palette.name, symbol: palette.symbol, colors: ordered(colors).map(round)}
  }),
}))

writeFileSync(new URL("../assets/palettes.js", import.meta.url), `// Generated by docs/scripts/palette-search.mjs, seed ${seed}. Do not edit by hand.\nexport const PALETTES = ${JSON.stringify(output)}\n`)
console.log(report.join("\n"))
