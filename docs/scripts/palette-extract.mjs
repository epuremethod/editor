// Extracts the five colors of each palette from its reference work and writes
// docs/assets/palettes.js.
//
//   node docs/scripts/palette-extract.mjs <folder>
//
// The folder keeps the downloaded works. It must be outside the repository.
// Needs ImageMagick. Teacher and All colors have agreed colors, not a work's.

import {execFileSync} from "node:child_process"
import {copyFileSync, existsSync, mkdirSync, writeFileSync} from "node:fs"
import {join, resolve} from "node:path"
import {fit, linear, toLab} from "../assets/lanes.js"
import {REFERENCES} from "../assets/references.js"

const folder = process.argv[2] && resolve(process.argv[2])
if (!folder) throw new Error("Give the folder that keeps the works.")
mkdirSync(folder, {recursive: true})

const entry = (name, symbol) => ({name, symbol})
const FAMILIES = [
  {name: "Everyday", symbol: "pencil", color: {l: 0.83, c: 0.16, h: 85}, palettes: [
    {...entry("All colors", "paints"), fixed: [{l: 0.5056, c: 0.154, h: 37.73}, {l: 0.7093, c: 0.1821, h: 131.97}, {l: 0.7922, c: 0.1021, h: 181.42}, {l: 0.4951, c: 0.2346, h: 266.31}, {l: 0.6272, c: 0.2783, h: 327.31}]},
    {...entry("Teacher", "cap"), teacher: true},
    entry("Ink", "nib"),
    entry("Highlighters", "marker"),
    entry("Pastel", "crayon"),
    entry("Primary", "shapes"),
  ]},
  {name: "Bright", symbol: "bulb", color: {l: 0.62, c: 0.25, h: 355}, palettes: [
    entry("Fluo", "bolt"),
    entry("Psychedelic", "spiral"),
    entry("Candy", "candy"),
    entry("Pop", "burst"),
    entry("Sunshine", "sun"),
    entry("Tropical", "palm"),
  ]},
  {name: "Nature", symbol: "leaf", color: {l: 0.58, c: 0.14, h: 145}, palettes: [
    entry("Forest", "pine"),
    entry("Meadow", "poppy"),
    entry("Sea", "wave"),
    entry("Desert", "cactus"),
    entry("Autumn", "acorn"),
    entry("Winter", "snowflake"),
  ]},
  {name: "City and night", symbol: "skyline", color: {l: 0.3, c: 0.09, h: 275}, palettes: [
    entry("City life", "umbrella"),
    entry("Concrete", "bricks"),
    entry("Rain", "rain"),
    entry("Night", "moon"),
    entry("Dusk", "bat"),
    entry("Street lights", "lamp"),
  ]},
  {name: "Earth and skin", symbol: "fingerprint", color: {l: 0.55, c: 0.12, h: 45}, palettes: [
    entry("Sepia", "camera"),
    entry("Earth", "wheat"),
    entry("Clay", "amphora"),
    entry("Light skin", "graces"),
    entry("Deep skin", "openhand"),
    entry("Old paper", "scroll"),
  ]},
  {name: "Watercolor", symbol: "brush", color: {l: 0.72, c: 0.09, h: 230}, transparent: true, palettes: [
    entry("Flowers", "tulip"),
    entry("Garden", "sprout"),
    entry("Sea wash", "boat"),
    entry("Sunset", "sunset"),
    entry("Sky", "cloud"),
    entry("Sepia wash", "drop"),
  ]},
]

const CELLS = 5
const CLUSTERS = 16
const VIVID_CLUSTERS = 8
const VIVID_FROM = 0.06
const SMALLEST_SHARE = 0.002
const SIDE = 180
const LIGHTNESS = [0.12, 0.98]
const CROP = 96
// This reference is a photograph of the painting in its frame, on a blue wall.
const CROPS = {Desert: 68}
// A color too small for the clusters, in percent of the work. A palette always keeps it.
const AREA_SIDE = 400
const AREA_BEST = 0.15
const AREAS = {
  Dusk: [{x: 68, y: 61, w: 16, h: 6}],
  "Street lights": [{x: 72, y: 68, w: 28, h: 18}],
  Primary: [{x: 91, y: 90, w: 8, h: 8}, {x: 3, y: 5, w: 15, h: 20, by: "light"}],
  Sunshine: [{x: 62, y: 60, w: 17, h: 12}],
  Sunset: [{x: 30, y: 38, w: 35, h: 10}],
  Sky: [{x: 5, y: 10, w: 25, h: 15}, {x: 3, y: 60, w: 17, h: 10, by: "light"}],
}

let state = 1
const random = () => {
  state ^= state << 13; state >>>= 0
  state ^= state >>> 17
  state ^= state << 5; state >>>= 0
  return state / 4294967296
}

const slug = name => name.toLowerCase().replace(/[^a-z]+/g, "-")

async function download(name, reference) {
  const file = join(folder, slug(name) + ".image")
  if (existsSync(file)) return file
  if (reference.image.startsWith("./")) {
    copyFileSync(new URL("../assets/" + reference.image.slice(2), import.meta.url), file)
    return file
  }
  for (let attempt = 0; attempt < 5; attempt++) {
    const response = await fetch(reference.image, {headers: {"User-Agent": "epure-docs-palette-extract/1.0"}})
    if (response.ok) {
      writeFileSync(file, Buffer.from(await response.arrayBuffer()))
      await new Promise(done => setTimeout(done, 1500))
      return file
    }
    if (response.status !== 429 && response.status < 500) throw new Error(`${name}: ${response.status}`)
    await new Promise(done => setTimeout(done, 5000 * (attempt + 1)))
  }
  throw new Error(`${name}: too many retries`)
}

const fromByte = v => { const s = v / 255; return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4 }
function labOfBytes(r, g, b) {
  const [x, y, z] = [fromByte(r), fromByte(g), fromByte(b)]
  const l = Math.cbrt(0.4122214708 * x + 0.5363325363 * y + 0.0514459929 * z)
  const m = Math.cbrt(0.2119034982 * x + 0.6806995451 * y + 0.1073969566 * z)
  const s = Math.cbrt(0.0883024619 * x + 0.2817188376 * y + 0.6299787005 * z)
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s]
}

// The margin often holds a frame or a scanner's edge, so the crop drops it.
function pixelsOf(file, crop) {
  const raw = execFileSync("magick", [file, "-gravity", "center", "-crop", `${crop}x${crop}%+0+0`, "+repage", "-resize", `${SIDE}x${SIDE}`, "-colorspace", "sRGB", "-depth", "8", "RGB:-"], {maxBuffer: 1 << 24})
  const pixels = []
  for (let i = 0; i + 2 < raw.length; i += 3) {
    const lab = labOfBytes(raw[i], raw[i + 1], raw[i + 2])
    pixels.push({lab, weight: 1 + 6 * Math.hypot(lab[1], lab[2])})
  }
  return pixels
}

function colorOfArea(file, {x, y, w, h, by}) {
  const toSide = percent => Math.round((percent * AREA_SIDE) / 100)
  const raw = execFileSync("magick", [file, "-resize", `${AREA_SIDE}x${AREA_SIDE}!`, "-crop", `${toSide(w)}x${toSide(h)}+${toSide(x)}+${toSide(y)}`, "+repage", "-colorspace", "sRGB", "-depth", "8", "RGB:-"], {maxBuffer: 1 << 24})
  const labs = []
  for (let i = 0; i + 2 < raw.length; i += 3) labs.push(labOfBytes(raw[i], raw[i + 1], raw[i + 2]))
  const measure = by === "light" ? lab => lab[0] : lab => Math.hypot(lab[1], lab[2])
  const best = labs.sort((p, q) => measure(q) - measure(p)).slice(0, Math.ceil(labs.length * AREA_BEST))
  const lab = [0, 1, 2].map(k => best.reduce((sum, p) => sum + p[k], 0) / best.length)
  return {lab, share: SMALLEST_SHARE, chroma: Math.hypot(lab[1], lab[2])}
}

const gap = (p, q) => Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2])

function seeds(pixels, count) {
  const centers = [pixels[Math.floor(random() * pixels.length)].lab]
  while (centers.length < count) {
    const scores = pixels.map(p => p.weight * Math.min(...centers.map(c => gap(p.lab, c))) ** 2)
    let left = random() * scores.reduce((a, b) => a + b, 0)
    let pick = pixels.length - 1
    for (let i = 0; i < scores.length; i++) { left -= scores[i]; if (left <= 0) { pick = i; break } }
    centers.push(pixels[pick].lab)
  }
  return centers
}

// A small vivid area matters more to the eye than its pixels say. So chroma
// weighs each pixel, and a second pass clusters only the vivid pixels.
function clusters(pixels, count, total) {
  if (pixels.length < count) return []
  let centers = seeds(pixels, count)
  let members = []
  for (let round = 0; round < 24; round++) {
    members = centers.map(() => [])
    for (const p of pixels) {
      let best = 0, least = Infinity
      centers.forEach((c, i) => { const d = gap(p.lab, c); if (d < least) { least = d; best = i } })
      members[best].push(p)
    }
    centers = centers.map((c, i) => {
      if (!members[i].length) return c
      const total = members[i].reduce((sum, p) => sum + p.weight, 0)
      return [0, 1, 2].map(k => members[i].reduce((sum, p) => sum + p.weight * p.lab[k], 0) / total)
    })
  }
  return centers
    .map((lab, i) => ({lab, share: members[i].length / total, chroma: Math.hypot(lab[1], lab[2])}))
    .filter(cluster => cluster.share >= SMALLEST_SHARE)
}

function least(group) {
  let value = 9
  for (let i = 0; i < group.length; i++) for (let j = i + 1; j < group.length; j++) value = Math.min(value, gap(group[i].lab, group[j].lab))
  return value
}

const presence = cluster => Math.sqrt(cluster.share) * (0.3 + 6 * cluster.chroma)

function choose(found, group = [], start = 0, best = {score: -Infinity}) {
  if (group.length === CELLS) {
    const score = 1.5 * least(group) + 0.15 * group.reduce((sum, cluster) => sum + presence(cluster), 0)
    if (score > best.score) { best.score = score; best.group = [...group] }
    return best
  }
  for (let i = start; i < found.length; i++) choose(found, [...group, found[i]], i + 1, best)
  return best
}

function colorOfLab([l, a, b]) {
  const lightness = Math.min(LIGHTNESS[1], Math.max(LIGHTNESS[0], l))
  const h = ((Math.atan2(b, a) * 180) / Math.PI + 360) % 360
  return {l: lightness, c: fit(lightness, Math.hypot(a, b), h), h}
}

async function extract(palette) {
  const file = await download(palette.name, REFERENCES[palette.name])
  const pixels = pixelsOf(file, CROPS[palette.name] || CROP)
  const kept = (AREAS[palette.name] || []).map(area => colorOfArea(file, area))
  const chromaOf = p => Math.hypot(p.lab[1], p.lab[2])
  const chromas = pixels.map(chromaOf).sort((a, b) => a - b)
  const floor = Math.max(VIVID_FROM, chromas[Math.floor(chromas.length * 0.8)])
  const vivid = pixels.filter(p => chromaOf(p) >= floor)
  const found = [...clusters(pixels, CLUSTERS, pixels.length), ...clusters(vivid, VIVID_CLUSTERS, pixels.length)]
  return choose(found, kept).group.map(cluster => colorOfLab(cluster.lab))
}

const VISIONS = {
  protanopia: [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
  deuteranopia: [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.01182, 0.04294, 0.968881]],
  tritanopia: [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.1476], [0.004733, 0.691367, 0.3039]],
}
const unit = v => Math.max(0, Math.min(1, v))
const seen = (rgb, matrix) => (matrix ? matrix.map(row => unit(row[0] * rgb[0] + row[1] * rgb[1] + row[2] * rgb[2])) : rgb)
function labOfRgb([r, g, b]) {
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s]
}
const brightness = rgb => 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]
const paperOf = bytes => brightness(bytes.map(fromByte))
const bytesOf = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16))
function colorOfHex(hex) {
  const [l, a, b] = labOfRgb(bytesOf(hex).map(fromByte))
  return {l, c: Math.hypot(a, b), h: ((Math.atan2(b, a) * 180) / Math.PI + 360) % 360}
}
const contrast = (rgb, paper) => (Math.max(brightness(rgb), paper) + 0.05) / (Math.min(brightness(rgb), paper) + 0.05)
const leastOfLabs = labs => least(labs.map(lab => ({lab})))

// Same order in both themes, so a stroke that remembers its cell follows the theme.
const TEACHER = {
  light: {paper: [0xfb, 0xfa, 0xf7], colors: ["#ff4807", "#882303", "#02a1af", "#272589", "#2e011a"]},
  dark: {paper: [0x17, 0x17, 0x1a], colors: ["#ee846d", "#9e4d0e", "#73ffff", "#565ea3", "#ffe203"]},
}

function teacherRing({paper, colors: hexes}) {
  const rgbs = hexes.map(hex => bytesOf(hex).map(fromByte))
  let smallest = 9
  for (const matrix of [null, ...Object.values(VISIONS)]) smallest = Math.min(smallest, leastOfLabs(rgbs.map(rgb => labOfRgb(seen(rgb, matrix)))))
  return {colors: hexes.map(colorOfHex), least: smallest, contrast: Math.min(...rgbs.map(rgb => contrast(rgb, paperOf(paper))))}
}

const round = c => ({l: +c.l.toFixed(4), c: +c.c.toFixed(4), h: +c.h.toFixed(2)})
const ordered = colors => {
  const grey = Math.max(...colors.map(c => c.c)) < 0.03
  return [...colors].sort(grey ? (a, b) => b.l - a.l : (a, b) => b.c - a.c)
}
const labOf = c => { const q = toLab(c); return [q.l, q.a, q.b] }

const report = []
const output = []
for (const family of FAMILIES) {
  const palettes = []
  for (const palette of family.palettes) {
    if (palette.teacher) {
      const light = teacherRing(TEACHER.light), dark = teacherRing(TEACHER.dark)
      report.push(`${family.name} / ${palette.name}: light ${light.least.toFixed(3)} contrast ${light.contrast.toFixed(2)}, dark ${dark.least.toFixed(3)} contrast ${dark.contrast.toFixed(2)}`)
      palettes.push({name: palette.name, symbol: palette.symbol, colors: light.colors.map(round), dark: dark.colors.map(round)})
      continue
    }
    const colors = palette.fixed || await extract(palette)
    report.push(`${family.name} / ${palette.name}: ${leastOfLabs(colors.map(labOf)).toFixed(3)}`)
    palettes.push({name: palette.name, symbol: palette.symbol, colors: ordered(colors).map(round)})
  }
  output.push({name: family.name, symbol: family.symbol, color: round({...family.color, c: fit(family.color.l, family.color.c, family.color.h)}), transparent: !!family.transparent, palettes})
}

writeFileSync(new URL("../assets/palettes.js", import.meta.url), `// Generated by docs/scripts/palette-extract.mjs. Do not edit by hand.\nexport const PALETTES = ${JSON.stringify(output)}\n`)
console.log(report.join("\n"))
