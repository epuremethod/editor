// The layout of a formula, from MathJax's SVG output: each sign's path with
// the transform that places it, each bar, and each text that MathJax has no
// path for. MathJax runs with its lite adaptor, so it needs no browser. The
// unit is a thousandth of an em; x goes right and y goes up, from the base
// of the line. A transform is [a, b, c, d, e, f], as in SVG.

import { mathjax } from "mathjax-full/js/mathjax.js"
import { TeX } from "mathjax-full/js/input/tex.js"
import { SVG } from "mathjax-full/js/output/svg.js"
import { liteAdaptor } from "mathjax-full/js/adaptors/liteAdaptor.js"
import { RegisterHTMLHandler } from "mathjax-full/js/handlers/html.js"
import { AllPackages } from "mathjax-full/js/input/tex/AllPackages.js"

let ready
const tools = () => {
  if (!ready) {
    const adaptor = liteAdaptor()
    RegisterHTMLHandler(adaptor)
    const document = mathjax.document("", {
      InputJax: new TeX({ packages: AllPackages.filter(name => name !== "bussproofs") }),
      OutputJax: new SVG({ fontCache: "none" }),
    })
    ready = { adaptor, document }
  }
  return ready
}

const numbers = text => (text.match(/-?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?/gi) ?? []).map(Number)

const times = ([a, b, c, d, e, f], [g, h, i, j, k, l]) => [
  a * g + c * h,
  b * g + d * h,
  a * i + c * j,
  b * i + d * j,
  a * k + c * l + e,
  b * k + d * l + f,
]
const identity = [1, 0, 0, 1, 0, 0]

const transformOf = text => {
  let matrix = identity
  for (const [, name, values] of (text ?? "").matchAll(/(translate|scale|matrix)\(([^)]*)\)/g)) {
    const [a, b, c, d, e, f] = numbers(values)
    if (name === "translate") matrix = times(matrix, [1, 0, 0, 1, a, b ?? 0])
    else if (name === "scale") matrix = times(matrix, [a, 0, 0, b ?? a, 0, 0])
    else matrix = times(matrix, [a, b, c, d, e, f])
  }
  return matrix
}

const placed = ([a, b, c, d, e, f], x, y) => [a * x + c * y + e, b * x + d * y + f]

/** The box of a rectangle through a transform with no turn. */
const boxOf = (matrix, x, y, width, height) => {
  const [x0, y0] = placed(matrix, x, y)
  const [x1, y1] = placed(matrix, x + width, y + height)
  return {
    left: Math.min(x0, x1),
    right: Math.max(x0, x1),
    bottom: Math.min(y0, y1),
    top: Math.max(y0, y1),
  }
}

/** The box of a path's points, its controls too: a little too large for a
 * curve, which is enough to place a sign. MathJax's paths are absolute. */
const boxOfPath = d => {
  const tokens = d.match(/[a-zA-Z]|-?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?/gi) ?? []
  const xs = []
  const ys = []
  let command = "M"
  let pair = 0
  for (const token of tokens) {
    if (/[a-zA-Z]/.test(token)) {
      command = token
      pair = 0
    } else if (command === "H") xs.push(Number(token))
    else if (command === "V") ys.push(Number(token))
    else {
      ;(pair % 2 === 0 ? xs : ys).push(Number(token))
      pair += 1
    }
  }
  if (xs.length === 0 || ys.length === 0) return null
  const left = Math.min(...xs)
  const bottom = Math.min(...ys)
  return { left, bottom, width: Math.max(...xs) - left, height: Math.max(...ys) - bottom }
}

/** The layout of a formula in TeX: `{width, height, depth, signs, texts,
 * bars}`, or `{error}` with the reason when MathJax cannot read it. A sign
 * is `{code, d, m, box, clip?, extra?}`: a path in its own units, its
 * transform, its box, and the box it is cut to when MathJax stretches it.
 * A stretched sign may have more paths: they are `extra`. A text is `{text, m}`,
 * in the units of its transform, at the em of the formula, y down. */
export const layout = (formula, display) => {
  const { adaptor, document } = tools()
  let root
  try {
    root = document.convert(formula, { display })
  } catch (failure) {
    return { error: failure.message }
  }
  const svg = adaptor.firstChild(root)
  const view = numbers(adaptor.getAttribute(svg, "viewBox") ?? "")
  const signs = []
  const texts = []
  const bars = []
  let error
  const value = (node, name) => Number(adaptor.getAttribute(node, name) ?? 0)
  const walks = (node, at, clip) => {
    if (error || adaptor.kind(node) === "#text") return
    const kind = adaptor.kind(node)
    if (adaptor.getAttribute(node, "data-mml-node") === "merror") {
      error =
        adaptor.getAttribute(node, "data-mjx-error") ||
        adaptor.getAttribute(node, "title") ||
        "The formula cannot be read"
      return
    }
    const here = times(at, transformOf(adaptor.getAttribute(node, "transform")))
    if (kind === "path") {
      const code = parseInt(adaptor.getAttribute(node, "data-c") ?? "", 16)
      const d = adaptor.getAttribute(node, "d") ?? ""
      const own = boxOfPath(d)
      if (!Number.isNaN(code) && own) {
        const box = boxOf(here, own.left, own.bottom, own.width, own.height)
        const extra = clip !== undefined && signs.some(sign => sign.clip === clip)
        signs.push({ code, d, m: here, box, ...(clip ? { clip } : {}), ...(extra ? { extra } : {}) })
      }
    } else if (kind === "rect") {
      bars.push(boxOf(here, value(node, "x"), value(node, "y"), value(node, "width"), value(node, "height")))
    } else if (kind === "text") {
      texts.push({ text: adaptor.textContent(node), m: here })
    } else if (kind === "svg") {
      // A stretched sign: its paths are cut to this box.
      const [vx = 0, vy = 0, vw = 0, vh = 0] = numbers(adaptor.getAttribute(node, "viewBox") ?? "")
      const x = value(node, "x")
      const y = value(node, "y")
      const width = value(node, "width")
      const height = value(node, "height")
      const sx = vw ? width / vw : 1
      const sy = vh ? height / vh : 1
      const inner = times(here, [sx, 0, 0, sy, x - vx * sx, y - vy * sy])
      const box = boxOf(here, x, y, width, height)
      adaptor.childNodes(node).forEach(child => walks(child, inner, box))
    } else {
      adaptor.childNodes(node).forEach(child => walks(child, here, clip))
    }
  }
  // The root group flips y: the drawing is told with y up already.
  const group = adaptor.firstChild(svg)
  const top = adaptor.kind(group) === "defs" ? adaptor.childNodes(svg)[1] : group
  adaptor.childNodes(top).forEach(child => walks(child, identity, undefined))
  if (error) return { error }
  const [, minY = 0, width = 0, height = 0] = view
  return { width, height: -minY, depth: height + minY, signs, texts, bars }
}
