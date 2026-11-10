// A picker for the orange, the purple and the green of Teacher, drawn in each
// element ".teacher-picker" of the page. Each color shows as a stroke on the
// light and the dark paper, as normal vision and the three color-blind visions
// see it. The strokes follow the ring counter-clockwise from 12 o'clock.

const PAPERS = [
  {name: "light", paper: "#fbfaf7", text: "#121212"},
  {name: "dark", paper: "#17171a", text: "#e8e8e8"},
]
const ACCENT = "#0e7896"
const TRIOS = {
  Teacher: ["#ff7438", "#9078e8", "#009e77"],
  Before: ["#b75d00", "#d01fb8", "#a341f2"],
  A: ["#db3903", "#118659", "#146ef7"],
  B: ["#cd483e", "#617d5b", "#146ef7"],
}
const NAMES = ["Orange", "Purple", "Green"]

// Viénot, Brettel and Mollon, on linear sRGB: the same matrices as
// docs/scripts/palette-extract.mjs.
const VISIONS = [
  ["Normal", null],
  ["Protanopia", [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]],
  ["Deuteranopia", [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.01182, 0.04294, 0.968881]]],
  ["Tritanopia", [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.1476], [0.004733, 0.691367, 0.3039]]],
]

// Contrast 4.58:1 on white and on black.
const BRIGHTNESS = 0.179

const unit = v => Math.max(0, Math.min(1, v))
const fromByte = v => { v /= 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4 }
const toByte = v => Math.round(255 * unit(v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055))
const linearOf = hex => [1, 3, 5].map(i => fromByte(parseInt(hex.slice(i, i + 2), 16)))
const hexOf = rgb => "#" + rgb.map(v => toByte(v).toString(16).padStart(2, "0")).join("")
const seen = (rgb, matrix) => (matrix ? matrix.map(row => unit(row[0] * rgb[0] + row[1] * rgb[1] + row[2] * rgb[2])) : rgb)
const brightness = rgb => 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]
const contrast = (a, b) => (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05)

function labOf([r, g, b]) {
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s]
}
function rgbOfLab([L, a, b]) {
  const l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
  const m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
  const s = (L - 0.0894841775 * a - 1.291485548 * b) ** 3
  return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s]
}
const gap = (p, q) => Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2])
const inside = rgb => rgb.every(v => v >= -1e-4 && v <= 1 + 1e-4)

// The color with the same hue at BRIGHTNESS, with as much of its chroma as sRGB holds.
function fitted(hex) {
  const [, a, b] = labOf(linearOf(hex))
  const chroma = Math.hypot(a, b), hue = Math.atan2(b, a)
  for (let c = chroma; c >= 0; c -= 0.002) {
    let low = 0, high = 1
    for (let k = 0; k < 40; k++) {
      const mid = (low + high) / 2
      if (brightness(rgbOfLab([mid, c * Math.cos(hue), c * Math.sin(hue)])) < BRIGHTNESS) low = mid
      else high = mid
    }
    const rgb = rgbOfLab([low, c * Math.cos(hue), c * Math.sin(hue)])
    if (inside(rgb)) return hexOf(rgb)
  }
  return hex
}

const STROKE = "M0 0q8-46 24-54"

function panel(paper, inks, matrix) {
  const show = hex => hexOf(seen(linearOf(hex), matrix))
  const strokes = inks.map((ink, i) => `<path d="${STROKE}" transform="translate(${12 + i * 36} 66)" stroke="${show(ink)}"/>`).join("")
  return `<svg viewBox="0 0 196 76" role="img"><rect width="196" height="76" rx="4" fill="${show(paper)}"/><g fill="none" stroke-width="6" stroke-linecap="round">${strokes}</g></svg>`
}

// The smallest distance in OKLab between two of the colors, as a vision sees them.
function smallest(hexes, matrix) {
  const labs = hexes.map(hex => labOf(seen(linearOf(hex), matrix)))
  let value = Infinity, pair = ""
  for (let i = 0; i < labs.length; i++)
    for (let j = i + 1; j < labs.length; j++) {
      const d = gap(labs[i], labs[j])
      if (d < value) { value = d; pair = `${NAMES[i] || "accent"}–${NAMES[j] || "accent"}` }
    }
  return {value, pair}
}

function mount(root) {
  let colors = [...TRIOS.Teacher]
  root.innerHTML = `
    <div class="teacher-picker__bar">
      ${NAMES.map((name, i) => `<label class="teacher-picker__pick"><input type="color" data-i="${i}"><span>${name}</span><code></code><small></small><button type="button" data-fit="${i}">fit 4.5:1</button></label>`).join("")}
    </div>
    <div class="teacher-picker__trios">Load: ${Object.keys(TRIOS).map(name => `<button type="button" data-trio="${name}">${name}</button>`).join("")}</div>
    <div class="teacher-picker__grid"></div>
    <table class="teacher-picker__scores"><thead><tr><th>Vision</th><th>Closest of the three</th><th>Closest to the accent</th></tr></thead><tbody></tbody></table>
    <p class="teacher-picker__legend">Strokes, left to right: the text color, the contrast color <code>${ACCENT}</code>, orange, purple, green: the ring counter-clockwise from 12 o'clock. A distance under 0.05 is hard to tell apart.</p>`
  const inputs = [...root.querySelectorAll("input[type=color]")]
  const grid = root.querySelector(".teacher-picker__grid")
  const scores = root.querySelector(".teacher-picker__scores tbody")

  function draw() {
    inputs.forEach((input, i) => {
      input.value = colors[i]
      const rgb = linearOf(colors[i])
      const pick = input.parentElement
      pick.querySelector("code").textContent = colors[i]
      const white = contrast(brightness(rgb), 1), black = contrast(brightness(rgb), 0)
      const low = Math.min(white, black)
      pick.querySelector("small").textContent = `${white.toFixed(2)} on white, ${black.toFixed(2)} on black`
      pick.classList.toggle("low", low < 4.5)
    })
    grid.innerHTML = `<span></span>${PAPERS.map(p => `<span class="teacher-picker__head">${p.name}</span>`).join("")}`
      + VISIONS.map(([name, matrix]) => `<span class="teacher-picker__head">${name}</span>${PAPERS.map(p => panel(p.paper, [p.text, ACCENT, ...colors], matrix)).join("")}`).join("")
    scores.innerHTML = VISIONS.map(([name, matrix]) => {
      const trio = smallest(colors, matrix)
      const accent = Math.min(...colors.map(c => gap(labOf(seen(linearOf(c), matrix)), labOf(seen(linearOf(ACCENT), matrix)))))
      const cell = v => `<td class="${v < 0.05 ? "low" : ""}">${v.toFixed(3)}</td>`
      return `<tr><td>${name}</td>${cell(trio.value).replace("</td>", ` <small>${trio.pair}</small></td>`)}${cell(accent)}</tr>`
    }).join("")
  }

  inputs.forEach(input => input.addEventListener("input", () => { colors[+input.dataset.i] = input.value; draw() }))
  root.addEventListener("click", e => {
    const fit = e.target.closest("[data-fit]"), trio = e.target.closest("[data-trio]")
    if (fit) { e.preventDefault(); colors[+fit.dataset.fit] = fitted(colors[+fit.dataset.fit]); draw() }
    if (trio) { colors = [...TRIOS[trio.dataset.trio]]; draw() }
  })
  draw()
}

document.querySelectorAll(".teacher-picker").forEach(mount)
