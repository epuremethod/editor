// Paints the ink with the GPU, as the Pen page's Painting part says. One
// canvas the size of the view, with 4 samples to a pixel, draws the ink that
// meets the view at each frame: the paint areas through the stencil, the
// finished lines in a few ranges of curves that the vertex shader cuts, the
// strokes that the finger moves or resizes, and the live stroke. A pan or a
// zoom changes a few uniforms. With the glaze on a backdrop, the ink is drawn
// alone first, copied, and laid once over the page. The painter watches the
// pad and owns the canvas and its context.

/** The paint areas' mesh. */
let vertex = `#version 300 es
in vec2 a_center;
in vec2 a_dir;
in float a_side;
in float a_half;
in float a_depth;
in vec4 a_color;
uniform vec2 u_origin;
uniform float u_k;
uniform vec2 u_size;
uniform vec2 u_offset;
uniform vec2 u_anchor;
uniform float u_scale;
out vec4 v_color;
void main() {
  vec2 pad = u_anchor + (a_center - u_anchor) * u_scale + u_offset + a_dir * abs(a_side) * a_half * u_scale;
  vec2 clip = (pad - u_origin) * u_k / u_size * 2.0 - 1.0;
  gl_Position = vec4(clip.x, -clip.y, a_depth * 2.0 - 1.0, 1.0);
  v_color = a_color;
}`

let fragment = `#version 300 es
precision mediump float;
in vec4 v_color;
out vec4 color;
void main() {
  color = vec4(v_color.rgb * v_color.a, v_color.a);
}`

let attributes = ["a_center", "a_dir", "a_side", "a_half", "a_depth", "a_color"]

/** The curves of the lines, read from their textures. */
let lineVertex = `#version 300 es
precision highp float;
precision highp int;
uniform vec2 u_origin;
uniform float u_k;
uniform vec2 u_size;
uniform vec2 u_offset;
uniform vec2 u_anchor;
uniform float u_scale;
${Curve.glsl}
out vec4 v_color;
void main() {
  Spot s = spot(gl_VertexID, u_k, 0.0, u_scale);
  vec2 pad = u_anchor + (s.center - u_anchor) * u_scale + u_offset + s.dir * s.halfWidth;
  vec2 clip = (pad - u_origin) * u_k / u_size * 2.0 - 1.0;
  gl_Position = vec4(clip.x, -clip.y, s.depth * 2.0 - 1.0, 1.0);
  v_color = s.color;
}`

let frame: (unit => unit) => unit = %raw(`callback => requestAnimationFrame(() => callback())`)

/** A mesh on the GPU: its vertex array, its buffers and their sizes. */
type gpu = {vao: Gl.vao, vbo: Gl.buffer, ibo: Gl.buffer, mutable vbytes: int, mutable ibytes: int}

type uniforms = {
  origin: Gl.location,
  k: Gl.location,
  size: Gl.location,
  offset: Gl.location,
  anchor: Gl.location,
  scale: Gl.location,
}

/** The places of a program's uniforms for the curves. */
type curving = {first: Gl.location, pieces: Gl.location, sides: Gl.location}

/** A table of `Lines` as a float texture, and the rows it holds. */
type table = {texture: Gl.texture, mutable rows: int}

/** The curves of some lines on the GPU, and their strokes. */
type tables = {curves: table, inks: table}

/** A range of curves to draw, with its widest half width. */
type drawn = {first: int, count: int, widest: float}

/** An effect's pass, compiled, with its uniforms' places. */
type compiled = {program: Gl.program, at: Dict.t<Gl.location>}

/** A texture of the size drawn, and the framebuffer that writes it. */
type copy = {texture: Gl.texture, target: Gl.framebuffer, mutable size: (int, int)}

/** What the shader effects need on the GPU: their programs by source, a
 * texture of the points written on this page, one of the strokes, a copy
 * that a screen pass reads, and a vertex array with no attributes. */
type effects = {
  programs: Dict.t<option<compiled>>,
  points: Gl.texture,
  strokes: Gl.texture,
  below: copy,
  empty: Gl.vao,
  mutable pointCount: int,
  mutable strokeCount: int,
  /** The strokes or the live stroke changed since the textures were sent. */
  mutable stale: bool,
}

/** What the backdrop needs on the GPU: its program, its uniforms' places,
 * the images sent by key, and the paper color it last read. */
type backs = {
  program: Gl.program,
  at: string => Gl.location,
  images: Dict.t<Gl.texture>,
  mutable paper: (string, array<float>),
}

/** The ink apart from the page, for the glaze on a backdrop: the program
 * that lays it, and its copy while a backdrop is glazed. */
type layer = {program: Gl.program, image: Gl.location, mutable copy: option<copy>}

type context = {
  program: Gl.program,
  u: uniforms,
  lineProgram: Gl.program,
  lu: uniforms,
  lc: curving,
  lines: tables,
  live: tables,
  areas: gpu,
  liveArea: gpu,
  fx: effects,
  back: backs,
  layer: layer,
}

/** What a frame draws for a view, as the R-tree found it: the ranges of
 * lines that stay, those that move, and the paint areas. */
type seen = {
  view: Ink.bounds,
  changes: int,
  moving: array<string>,
  still: array<drawn>,
  moves: array<drawn>,
  areas: array<(string, Area.t)>,
}

/** What the painter measures of itself, for a meter on a dev page: the
 * start and the JS time of each draw in the last second, in ms, and the
 * curves the last frame drew. */
type meter = {
  mutable draws: array<(float, float)>,
  mutable curves: int,
  mutable total: int,
}

let meterOf = () => {draws: [], curves: 0, total: 0}

let clock: unit => float = %raw(`() => performance.now()`)

/** Keeps a draw, and lets go of the draws older than a second. */
let measures = (meter: meter, ~start, ~took) => {
  meter.draws->Array.push((start, took))
  while meter.draws->Array.get(0)->Option.mapOr(false, ((at, _)) => at < start -. 1000.) {
    meter.draws->Array.shift->ignore
  }
}

type t = {
  pad: Pad.t,
  meter: meter,
  host: Dom.element,
  canvas: Dom.element,
  gl: Gl.t,
  mutable context: option<context>,
  ribbons: Ribbons.t,
  live: Ribbons.live,
  /** The areas changed since they were last sent. */
  mutable areasChanged: bool,
  /** The last views asked, with what they draw. */
  mutable seen: array<seen>,
  mutable ratio: float,
  mutable asked: bool,
  mutable stops: array<unit => unit>,
}

/** Where a frame looks: the pad point at its top left corner, and the
 * pixels for one pad unit. */
type frame = {x: float, y: float, k: float}

let viewed = (painter: t): frame => {
  let view = painter.pad.view
  {x: view.x, y: view.y, k: view.zoom *. painter.ratio}
}

/** The pad's rectangle that a frame of `w` by `h` pixels shows. */
let viewOf = (frame: frame, ~w, ~h): Ink.bounds => {
  left: frame.x,
  top: frame.y,
  right: frame.x +. Int.toFloat(w) /. frame.k,
  bottom: frame.y +. Int.toFloat(h) /. frame.k,
}

/** A frame, an effect's grown ribbons and a snapshot each ask their own
 * view: the painter keeps this many answers. */
let viewsKept = 4

/** What a frame draws for a view. The R-tree is asked again only when the
 * view, the canvas size, the strokes or the moving strokes change. */
let seenIn = (painter: t, view: Ink.bounds) => {
  let pad = painter.pad
  let ribbons = painter.ribbons
  let moving = pad.hand == Moving || pad.hand == Sizing ? pad.selection : []
  switch painter.seen->Array.find(seen =>
    seen.view == view && seen.changes == ribbons.changes && seen.moving == moving
  ) {
  | Some(seen) => seen
  | None => {
      let (still, moves) = Ribbons.parts(ribbons, ~view, ~moving)
      let drawn = ((first, count)) => {first, count, widest: Ribbons.widestIn(ribbons.lines, (first, count))}
      let seen = {
        view,
        changes: ribbons.changes,
        moving,
        still: still->Array.map(drawn),
        moves: moves->Array.map(drawn),
        areas: Ribbons.areasIn(ribbons, ~view, ~moving),
      }
      painter.seen = [
        seen,
        ...painter.seen
        ->Array.filter(one => one.changes == ribbons.changes)
        ->Array.slice(~start=0, ~end=viewsKept - 1),
      ]
      seen
    }
  }
}

let gpuOf = (gl: Gl.t) => {
  let vao = Gl.createVertexArray(gl)
  let vbo = Gl.createBuffer(gl)
  let ibo = Gl.createBuffer(gl)
  Gl.bindVertexArray(gl, vao)
  Gl.bindBuffer(gl, Gl.arrayBuffer, vbo)
  Gl.bindBuffer(gl, Gl.elementBuffer, ibo)
  let floatAt = (index, size, offset) => {
    Gl.enableAttrib(gl, index)
    Gl.attribPointer(gl, index, size, Gl.float, false, Ribbon.stride, offset)
  }
  floatAt(0, 2, 0)
  floatAt(1, 2, 8)
  floatAt(2, 1, 16)
  floatAt(3, 1, 20)
  floatAt(4, 1, 24)
  Gl.enableAttrib(gl, 5)
  Gl.attribPointer(gl, 5, 4, Gl.unsignedByte, true, Ribbon.stride, 28)
  {vao, vbo, ibo, vbytes: 0, ibytes: 0}
}

/** Sends a mesh's vertices and indices from these counts on. A mesh that
 * outgrew its buffers is sent whole. */
let sends = (gl: Gl.t, gpu: gpu, mesh: Ribbon.mesh, ~fromVertex, ~fromIndex) => {
  Gl.bindVertexArray(gl, gpu.vao)
  Gl.bindBuffer(gl, Gl.arrayBuffer, gpu.vbo)
  let vbytes = ArrayBuffer.byteLength(mesh.data)
  let ibytes = TypedArray.byteLength(mesh.indices)
  let (fromVertex, fromIndex) = if vbytes > gpu.vbytes || ibytes > gpu.ibytes {
    Gl.bufferSize(gl, Gl.arrayBuffer, vbytes, Gl.dynamicDraw)
    Gl.bufferSize(gl, Gl.elementBuffer, ibytes, Gl.dynamicDraw)
    gpu.vbytes = vbytes
    gpu.ibytes = ibytes
    (0, 0)
  } else {
    (fromVertex, fromIndex)
  }
  // A length of 0 would send the whole rest of the source.
  if mesh.vertices > fromVertex {
    let start = fromVertex * Ribbon.stride
    Gl.bufferSubData(gl, Gl.arrayBuffer, start, mesh.b, start, mesh.vertices * Ribbon.stride - start)
  }
  if mesh.count > fromIndex {
    Gl.bufferSubData(gl, Gl.elementBuffer, fromIndex * 4, mesh.indices, fromIndex, mesh.count - fromIndex)
  }
}

/** Sends a table from the first item that changed: the texels of one row,
 * or the whole rows. A table that outgrew its texture is sent whole. */
let sendsRows = (gl: Gl.t, table: table, data: Float32Array.t, ~changed, ~count, ~texels) => {
  let rows = TypedArray.length(data) / Lines.rowFloats
  Gl.bindTexture(gl, Gl.texture2d, table.texture)
  if rows != table.rows {
    Gl.texImageFloats(gl, 1024, rows, data)
    table.rows = rows
  } else if count > changed {
    let first = changed * texels
    let end = count * texels
    let row = first / 1024
    if (end - 1) / 1024 == row {
      let part = data->TypedArray.subarray(~start=first * 4, ~end=end * 4)
      Gl.texSubFloats(gl, mod(first, 1024), row, end - first, 1, part)
    } else {
      let last = (end + 1023) / 1024
      let part = data->TypedArray.subarray(~start=row * Lines.rowFloats, ~end=last * Lines.rowFloats)
      Gl.texSubFloats(gl, 0, row, 1024, last - row, part)
    }
  }
}

/** The curves and the strokes of some lines that changed, sent. */
let sendsLines = (gl: Gl.t, tables: tables, lines: Lines.t) => {
  sendsRows(gl, tables.curves, lines.curves, ~changed=lines.changed, ~count=lines.count, ~texels=Lines.curveFloats / 4)
  sendsRows(gl, tables.inks, lines.strokes, ~changed=lines.strokeChanged, ~count=lines.strokeCount, ~texels=Lines.strokeFloats / 4)
  lines.changed = lines.count
  lines.strokeChanged = lines.strokeCount
}

/** The colors the page gives, read again when its theme changes. */
let readsTheme = (painter: t) => {
  let pad = painter.pad
  let read = name => Ink.readToken(Canvas.cssVar(painter.host, `--pen-teach-${name}`))
  let tokens: Ink.tokens = {
    main: read("main"),
    green: read("green"),
    purple: read("purple"),
    orange: read("orange"),
    contrast: read("contrast"),
  }
  if tokens != pad.tokens {
    pad.tokens = tokens
  }
}

let looks = (pad: Pad.t): Ribbons.looks =>
  (stroke, ~depth) => Look.make(stroke, ~theme=pad.theme, ~tokens=pad.tokens, ~settings=pad.settings, ~depth)

/** A texture read texel by texel, or smoothly. */
let textureOf = (gl: Gl.t, ~filter) => {
  let texture = Gl.createTexture(gl)
  Gl.bindTexture(gl, Gl.texture2d, texture)
  Gl.texParameteri(gl, Gl.texture2d, Gl.minFilter, filter)
  Gl.texParameteri(gl, Gl.texture2d, Gl.magFilter, filter)
  Gl.texParameteri(gl, Gl.texture2d, Gl.wrapS, Gl.clampToEdge)
  Gl.texParameteri(gl, Gl.texture2d, Gl.wrapT, Gl.clampToEdge)
  texture
}

let copyOf = (gl: Gl.t) => {
  texture: textureOf(gl, ~filter=Gl.linear),
  target: Gl.createFramebuffer(gl),
  size: (0, 0),
}

let effectsOf = (gl: Gl.t) => {
  programs: Dict.make(),
  points: textureOf(gl, ~filter=Gl.nearest),
  strokes: textureOf(gl, ~filter=Gl.nearest),
  below: copyOf(gl),
  empty: Gl.createVertexArray(gl),
  pointCount: 0,
  strokeCount: 0,
  stale: true,
}

/** A tile of the backdrop: a quad of the pad, with its image. */
let backVertex = `#version 300 es
uniform vec4 u_rect;
uniform vec2 u_origin;
uniform float u_k;
uniform vec2 u_size;
out vec2 v_uv;
void main() {
  vec2 corner = vec2(float(gl_VertexID & 1), float(gl_VertexID >> 1));
  vec2 pad = u_rect.xy + corner * u_rect.zw;
  vec2 clip = (pad - u_origin) * u_k / u_size * 2.0 - 1.0;
  gl_Position = vec4(clip.x, -clip.y, 0.0, 1.0);
  v_uv = corner;
}`

let backFragment = `#version 300 es
precision mediump float;
uniform sampler2D u_image;
in vec2 v_uv;
out vec4 color;
void main() {
  color = texture(u_image, v_uv);
}`

let backsOf = (gl: Gl.t) => {
  let program = Gl.program(gl, ~vertex=backVertex, ~fragment=backFragment, ~attributes=[])
  {program, at: name => Gl.uniformLocation(gl, program, name), images: Dict.make(), paper: ("", [])}
}

/** The ink layer, one texel to a pixel. */
let layerVertex = `#version 300 es
void main() {
  gl_Position = vec4(float((gl_VertexID & 1) * 4 - 1), float((gl_VertexID >> 1) * 4 - 1), 0.0, 1.0);
}`

let layerFragment = `#version 300 es
precision mediump float;
uniform mediump sampler2D u_layer;
out vec4 color;
void main() {
  color = texelFetch(u_layer, ivec2(gl_FragCoord.xy), 0);
}`

let layerOf = (gl: Gl.t) => {
  let program = Gl.program(gl, ~vertex=layerVertex, ~fragment=layerFragment, ~attributes=[])
  {program, image: Gl.uniformLocation(gl, program, "u_layer"), copy: None}
}

let freesLayer = (gl: Gl.t, layer: layer) =>
  layer.copy->Option.forEach(copy => {
    Gl.deleteFramebuffer(gl, copy.target)
    Gl.deleteTexture(gl, copy.texture)
    layer.copy = None
  })

/** A CSS color as red, green and blue from 0 to 1, as the browser reads it. */
let rgbOf: string => array<float> = %raw(`css => {
  const canvas = document.createElement("canvas")
  canvas.width = canvas.height = 1
  const context = canvas.getContext("2d", {willReadFrequently: true})
  context.fillStyle = css
  context.fillRect(0, 0, 1, 1)
  const [r, g, b] = context.getImageData(0, 0, 1, 1).data
  return [r / 255, g / 255, b / 255]
}`)

let paperOf = (back: backs, paper: string) => {
  let (read, rgb) = back.paper
  if read == paper {
    rgb
  } else {
    let rgb = rgbOf(paper)
    back.paper = (paper, rgb)
    rgb
  }
}

/** An image sent to the GPU once, with its smaller levels: a far zoom reads
 * them, so the print does not shimmer. */
let imageOf = (gl: Gl.t, back: backs, tile: Backdrop.tile) =>
  switch back.images->Dict.get(tile.key) {
  | Some(texture) => texture
  | None => {
      let texture = Gl.createTexture(gl)
      Gl.bindTexture(gl, Gl.texture2d, texture)
      Gl.pixelStorei(gl, Gl.unpackPremultiply, true)
      Gl.texImageOf(gl, tile.image)
      Gl.pixelStorei(gl, Gl.unpackPremultiply, false)
      Gl.generateMipmap(gl)
      Gl.texParameteri(gl, Gl.texture2d, Gl.minFilter, Gl.linearMipmapLinear)
      Gl.texParameteri(gl, Gl.texture2d, Gl.magFilter, Gl.linear)
      Gl.texParameteri(gl, Gl.texture2d, Gl.wrapS, Gl.clampToEdge)
      Gl.texParameteri(gl, Gl.texture2d, Gl.wrapT, Gl.clampToEdge)
      back.images->Dict.set(tile.key, texture)
      texture
    }
  }

/** The backdrop's tiles in order, then the images it no longer keeps go. */
let drawsBackdrop = (painter: t, context: context, backdrop: Backdrop.t, ~frame: frame, ~w, ~h) => {
  let gl = painter.gl
  let back = context.back
  Gl.useProgram(gl, back.program)
  Gl.uniform2f(gl, back.at("u_origin"), frame.x, frame.y)
  Gl.uniform1f(gl, back.at("u_k"), frame.k)
  Gl.uniform2f(gl, back.at("u_size"), Int.toFloat(w), Int.toFloat(h))
  Gl.uniform1i(gl, back.at("u_image"), 0)
  Gl.disable(gl, Gl.depthTest)
  Gl.disable(gl, Gl.stencilTest)
  Gl.enable(gl, Gl.blend)
  Gl.blendFunc(gl, Gl.one, Gl.oneMinusSrcAlpha)
  Gl.activeTexture(gl, Gl.textureUnit0)
  Gl.bindVertexArray(gl, context.fx.empty)
  backdrop.tiles->Array.forEach(tile => {
    Gl.bindTexture(gl, Gl.texture2d, imageOf(gl, back, tile))
    Gl.uniform4f(gl, back.at("u_rect"), tile.x, tile.y, tile.width, tile.height)
    Gl.drawArrays(gl, Gl.triangleStrip, 0, 4)
  })
  let keeps = Backdrop.keeps(backdrop)
  back.images
  ->Dict.toArray
  ->Array.forEach(((key, texture)) =>
    if !(keeps->Set.has(key)) {
      Gl.deleteTexture(gl, texture)
      back.images->Dict.delete(key)
    }
  )
}

/** The images of a backdrop taken away. */
let dropsBackdrop = (painter: t, context: context) =>
  context.back.images
  ->Dict.toArray
  ->Array.forEach(((key, texture)) => {
    Gl.deleteTexture(painter.gl, texture)
    context.back.images->Dict.delete(key)
  })

let tablesOf = (gl: Gl.t) => {
  curves: {texture: textureOf(gl, ~filter=Gl.nearest), rows: 0},
  inks: {texture: textureOf(gl, ~filter=Gl.nearest), rows: 0},
}

let uniformsOf = (gl: Gl.t, program) => {
  let at = name => Gl.uniformLocation(gl, program, name)
  {
    origin: at("u_origin"),
    k: at("u_k"),
    size: at("u_size"),
    offset: at("u_offset"),
    anchor: at("u_anchor"),
    scale: at("u_scale"),
  }
}

/** The strokes that the finger moves or resizes take its shift. */
let shifts = (gl: Gl.t, ~offset, ~anchor, ~scale, shift: Ink.shift) => {
  Gl.uniform2f(gl, offset, shift.offset.x, shift.offset.y)
  Gl.uniform2f(gl, anchor, shift.anchor.x, shift.anchor.y)
  Gl.uniform1f(gl, scale, shift.k)
}

let shiftsBy = (gl: Gl.t, u: uniforms, shift) =>
  shifts(gl, ~offset=u.offset, ~anchor=u.anchor, ~scale=u.scale, shift)

let setsUp = (painter: t) => {
  let gl = painter.gl
  let program = Gl.program(gl, ~vertex, ~fragment, ~attributes)
  let lineProgram = Gl.program(gl, ~vertex=lineVertex, ~fragment, ~attributes=[])
  let at = name => Gl.uniformLocation(gl, lineProgram, name)
  Gl.useProgram(gl, lineProgram)
  Gl.uniform1i(gl, at("u_curves"), 0)
  Gl.uniform1i(gl, at("u_inks"), 1)
  painter.context = Some({
    program,
    u: uniformsOf(gl, program),
    lineProgram,
    lu: uniformsOf(gl, lineProgram),
    lc: {first: at("u_first"), pieces: at("u_pieces"), sides: at("u_sides")},
    lines: tablesOf(gl),
    live: tablesOf(gl),
    areas: gpuOf(gl),
    liveArea: gpuOf(gl),
    fx: effectsOf(gl),
    back: backsOf(gl),
    layer: layerOf(gl),
  })
  painter.ribbons.lines.changed = 0
  painter.ribbons.lines.strokeChanged = 0
  painter.live.lines.changed = 0
  painter.live.lines.strokeChanged = 0
  painter.areasChanged = true
}

/** The textures of some lines, on two units. */
let binds = (gl: Gl.t, tables: tables, ~unit) => {
  Gl.activeTexture(gl, Gl.textureUnit0 + unit)
  Gl.bindTexture(gl, Gl.texture2d, tables.curves.texture)
  Gl.activeTexture(gl, Gl.textureUnit0 + unit + 1)
  Gl.bindTexture(gl, Gl.texture2d, tables.inks.texture)
  Gl.activeTexture(gl, Gl.textureUnit0)
}

/** Ranges of curves, one call each, with the program in use and its
 * textures bound. A range takes as many sides as its widest half disc
 * needs, `grown` pad units wider, at the `scale` of a resize. */
let drawsCurves = (gl: Gl.t, c: curving, parts: array<drawn>, ~k, ~grown=0., ~scale=1.) => {
  let pieces = Curve.piecesAt(~scale=k *. scale)
  Gl.uniform1i(gl, c.pieces, pieces)
  parts->Array.forEach(part =>
    if part.count > 0 {
      let sides = Curve.sidesOf((part.widest *. scale +. grown) *. k)
      Gl.uniform1i(gl, c.first, part.first)
      Gl.uniform1i(gl, c.sides, sides)
      Gl.drawArrays(gl, Gl.triangleStrip, 0, part.count * Curve.vertices(~pieces, ~sides))
    }
  )
}

/** The live stroke's curves, as one range. */
let liveDrawn = (live: Ribbons.live) => {
  let count = live.lines.count
  [{first: 0, count, widest: Ribbons.widestIn(live.lines, (0, count))}]
}

let draw = (gl: Gl.t, (start, count)) =>
  if count > 0 {
    Gl.drawElements(gl, Gl.triangles, count, Gl.unsignedInt, start * 4)
  }

/** A paint area through the stencil: its fan inverts the stencil, its cuts
 * clear it, and its quad lays the color where it is set, and clears it. */
let drawsArea = (gl: Gl.t, area: Area.t) => {
  Gl.colorMask(gl, false, false, false, false)
  Gl.stencilFunc(gl, Gl.always, 0, 255)
  Gl.stencilOp(gl, Gl.keep, Gl.keep, Gl.invert)
  draw(gl, area.fan)
  Gl.stencilOp(gl, Gl.keep, Gl.keep, Gl.zero)
  draw(gl, area.cuts)
  Gl.colorMask(gl, true, true, true, true)
  Gl.stencilFunc(gl, Gl.notEqual, 0, 255)
  draw(gl, area.quad)
}

/** Where a program draws, with no shift. */
let frames = (gl: Gl.t, u: uniforms, ~frame: frame, ~w, ~h) => {
  Gl.uniform2f(gl, u.origin, frame.x, frame.y)
  Gl.uniform1f(gl, u.k, frame.k)
  Gl.uniform2f(gl, u.size, Int.toFloat(w), Int.toFloat(h))
  shiftsBy(gl, u, Ink.noShift)
}

/** The pen's own ink: the paint areas, the finished lines, the strokes that
 * move and the live stroke. */
let drawsInk = (painter: t, context: context, ~frame: frame, ~w, ~h) => {
  let gl = painter.gl
  let pad = painter.pad
  let u = context.u
  Gl.useProgram(gl, context.program)
  frames(gl, u, ~frame, ~w, ~h)
  Gl.enable(gl, Gl.blend)
  Gl.blendFunc(gl, Gl.one, Gl.oneMinusSrcAlpha)
  let seen = seenIn(painter, viewOf(frame, ~w, ~h))
  let shift = Pad.shiftOf(pad)
  let shiftsArea = (id: string) => shiftsBy(gl, u, seen.moving->Array.includes(id) ? shift : Ink.noShift)
  // The paint areas, behind every line.
  Gl.disable(gl, Gl.depthTest)
  Gl.enable(gl, Gl.stencilTest)
  Gl.bindVertexArray(gl, context.areas.vao)
  seen.areas->Array.forEach(((id, area)) => {
    shiftsArea(id)
    drawsArea(gl, area)
  })
  Gl.disable(gl, Gl.stencilTest)
  shiftsBy(gl, u, Ink.noShift)
  // The finished lines: each pixel of a stroke is written once.
  let lu = context.lu
  Gl.useProgram(gl, context.lineProgram)
  frames(gl, lu, ~frame, ~w, ~h)
  Gl.clear(gl, Gl.depthBit)
  Gl.enable(gl, Gl.depthTest)
  Gl.depthFunc(gl, Gl.less)
  Gl.bindVertexArray(gl, context.fx.empty)
  binds(gl, context.lines, ~unit=0)
  drawsCurves(gl, context.lc, seen.still, ~k=frame.k)
  let counted = (sum, part: drawn) => sum + part.count
  painter.meter.curves =
    seen.still->Array.reduce(0, counted) + seen.moves->Array.reduce(0, counted) + painter.live.lines.count
  painter.meter.total = painter.ribbons.lines.count
  if seen.moves != [] {
    Gl.clear(gl, Gl.depthBit)
    shiftsBy(gl, lu, shift)
    drawsCurves(gl, context.lc, seen.moves, ~k=frame.k, ~scale=shift.k)
    shiftsBy(gl, lu, Ink.noShift)
  }
  // The live stroke, on top.
  switch painter.live.area {
  | Some(area) => {
      Gl.useProgram(gl, context.program)
      Gl.bindVertexArray(gl, context.liveArea.vao)
      Gl.disable(gl, Gl.depthTest)
      Gl.enable(gl, Gl.stencilTest)
      drawsArea(gl, area)
      Gl.disable(gl, Gl.stencilTest)
    }
  | None => {
      binds(gl, context.live, ~unit=0)
      drawsCurves(gl, context.lc, liveDrawn(painter.live), ~k=frame.k)
    }
  }
}

/** The effect's program for a pass, compiled once for each source. A pass
 * that does not compile draws nothing, and says why once. */
let compiledOf = (painter: t, fx: effects, pass: Effect.pass) =>
  Effect.sources(pass)->Option.flatMap(((vertex, fragment)) => {
    let key = vertex ++ "\n//\n" ++ fragment
    switch fx.programs->Dict.get(key) {
    | Some(known) => known
    | None => {
        let made = try {
          let program = Gl.program(painter.gl, ~vertex, ~fragment, ~attributes=[])
          Some({program, at: Dict.make()})
        } catch {
        | JsExn(error) => {
            Console.error2("pen: an effect's pass does not compile", error)
            None
          }
        }
        fx.programs->Dict.set(key, made)
        made
      }
    }
  })

/** A float texture 1024 texels wide, a row of 4 floats in each texel. */
let sendsTable = (gl: Gl.t, texture, rows: array<array<float>>) => {
  let count = rows->Array.length
  let width = Math.Int.max(1, Math.Int.min(1024, count))
  let height = Math.Int.max(1, (count + 1023) / 1024)
  let data = Float32Array.fromLength(width * height * 4)
  rows->Array.forEachWithIndex((row, index) =>
    row->Array.forEachWithIndex((value, k) => TypedArray.set(data, index * 4 + k, value))
  )
  Gl.bindTexture(gl, Gl.texture2d, texture)
  Gl.texImageFloats(gl, width, height, data)
}

/** A particle reads at most this many points, the last written. */
let pointsKept = 16384

/** The strokes, and the points the pen wrote on this page, for the
 * effects. The live stroke comes after the finished ones. */
let sendsData = (painter: t, fx: effects) => {
  let pad = painter.pad
  let ribbons = painter.ribbons
  let strokes = pad.strokes
  let timeOf = (stroke: Pad.stroke, point: option<Ink.point>) =>
    ribbons.fresh->Set.has(stroke.id)
      ? point->Option.flatMap(point => point.t)->Option.mapOr(Ribbons.never, t => t /. 1000.)
      : Ribbons.never
  let rowOf = (stroke: Pad.stroke, total) => [total, timeOf(stroke, stroke.raw[0]), timeOf(stroke, stroke.raw->Array.at(-1)), 0.]
  let rows = strokes->Array.mapWithIndex((stroke, index) => rowOf(stroke, Lines.totalOf(ribbons.lines, index)))
  pad.live->Option.forEach(live => rows->Array.push(rowOf(live, painter.live.total)))
  sendsTable(painter.gl, fx.strokes, rows)
  fx.strokeCount = rows->Array.length
  let points = []
  let adds = (stroke: Pad.stroke, seed) =>
    if ribbons.fresh->Set.has(stroke.id) {
      stroke.raw->Array.forEach(point =>
        point.t->Option.forEach(t => points->Array.push([point.x, point.y, t /. 1000., Int.toFloat(seed)]))
      )
    }
  strokes->Array.forEachWithIndex(adds)
  pad.live->Option.forEach(live => adds(live, strokes->Array.length))
  let sorted = points->Array.toSorted((a, b) => a->Array.getUnsafe(2) -. b->Array.getUnsafe(2))
  let kept = sorted->Array.slice(~start=Math.Int.max(0, sorted->Array.length - pointsKept))
  sendsTable(painter.gl, fx.points, kept)
  fx.pointCount = kept->Array.length
  fx.stale = false
}

let blends = (gl: Gl.t, blend: option<Effect.blend>) =>
  switch blend {
  | Some(Add) => Gl.blendFunc(gl, Gl.one, Gl.one)
  | Some(Multiply) => Gl.blendFunc(gl, Gl.dstColor, Gl.oneMinusSrcAlpha)
  | Some(Screen) => Gl.blendFunc(gl, Gl.one, Gl.oneMinusSrcColor)
  | Some(Over) | None => Gl.blendFunc(gl, Gl.one, Gl.oneMinusSrcAlpha)
  }

/** One pass of an effect, after its program is in use. */
let drawsPass = (painter: t, context: context, compiled: compiled, pass: Effect.pass, ~frame, ~w, ~h, ~now) => {
  let gl = painter.gl
  let pad = painter.pad
  let fx = context.fx
  let view = pad.view
  let at = name =>
    switch compiled.at->Dict.get(name) {
    | Some(place) => place
    | None => {
        let place = Gl.uniformLocation(gl, compiled.program, name)
        compiled.at->Dict.set(name, place)
        place
      }
    }
  let (start, grow) = switch pass {
  | Ribbon({?start, ?grow}) => (start, grow)
  | Particles({?start}) | Screen({?start}) => (start, None)
  | Ink => (None, None)
  }
  let tip = pad.live->Option.flatMap(live => live.raw->Array.at(-1))
  Gl.uniform1f(gl, at("u_time"), now)
  Gl.uniform1f(gl, at("u_start"), start->Option.getOr(0.))
  Gl.uniform2f(gl, at("u_origin"), view.x, view.y)
  Gl.uniform1f(gl, at("u_zoom"), view.zoom)
  Gl.uniform1f(gl, at("u_ratio"), painter.ratio)
  Gl.uniform2f(gl, at("u_size"), Int.toFloat(w), Int.toFloat(h))
  let shiftsFx = shift => shifts(gl, ~offset=at("u_offset"), ~anchor=at("u_anchor"), ~scale=at("u_scale"), shift)
  shiftsFx(Ink.noShift)
  Gl.uniform1f(gl, at("u_grow"), grow->Option.getOr(0.))
  switch tip {
  | Some(tip) => Gl.uniform3f(gl, at("u_pointer"), tip.x, tip.y, 1.)
  | None => Gl.uniform3f(gl, at("u_pointer"), 0., 0., 0.)
  }
  Gl.uniform1f(gl, at("u_dark"), pad.theme == "dark" ? 1. : 0.)
  let (h0, h1, h2, h3) = pad.host
  Gl.uniform4f(gl, at("u_host"), h0, h1, h2, h3)
  Gl.uniform1i(gl, at("u_pointCount"), fx.pointCount)
  Gl.uniform1i(gl, at("u_strokeCount"), fx.strokeCount)
  [(fx.points, "u_points"), (fx.strokes, "u_strokes"), (fx.below.texture, "u_below")]->Array.forEachWithIndex((
    (texture, name),
    unit,
  ) => {
    Gl.activeTexture(gl, Gl.textureUnit0 + unit)
    Gl.bindTexture(gl, Gl.texture2d, texture)
    Gl.uniform1i(gl, at(name), unit)
  })
  Gl.activeTexture(gl, Gl.textureUnit0)
  switch pass {
  | Ribbon({?blend}) => {
      Gl.enable(gl, Gl.blend)
      blends(gl, blend)
      Gl.clear(gl, Gl.depthBit)
      Gl.enable(gl, Gl.depthTest)
      Gl.depthFunc(gl, Gl.less)
      Gl.bindVertexArray(gl, fx.empty)
      let grown = grow->Option.getOr(0.) /. view.zoom
      let seen = seenIn(painter, Ribbons.grown(viewOf(frame, ~w, ~h), grown))
      let c = {first: at("u_first"), pieces: at("u_pieces"), sides: at("u_sides")}
      Gl.uniform1i(gl, at("u_curves"), 3)
      Gl.uniform1i(gl, at("u_inks"), 4)
      binds(gl, context.lines, ~unit=3)
      drawsCurves(gl, c, seen.still, ~k=frame.k, ~grown)
      if seen.moves != [] {
        Gl.clear(gl, Gl.depthBit)
        let shift = Pad.shiftOf(pad)
        shiftsFx(shift)
        drawsCurves(gl, c, seen.moves, ~k=frame.k, ~grown, ~scale=shift.k)
        shiftsFx(Ink.noShift)
      }
      if painter.live.area == None {
        binds(gl, context.live, ~unit=3)
        drawsCurves(gl, c, liveDrawn(painter.live), ~k=frame.k, ~grown)
      }
      Gl.disable(gl, Gl.depthTest)
    }
  | Particles({count, ?blend}) => {
      Gl.enable(gl, Gl.blend)
      blends(gl, blend)
      Gl.disable(gl, Gl.depthTest)
      Gl.bindVertexArray(gl, fx.empty)
      Gl.drawArraysInstanced(gl, Gl.triangleStrip, 0, 4, count)
    }
  | Screen(_) => {
      Gl.disable(gl, Gl.blend)
      Gl.disable(gl, Gl.depthTest)
      Gl.bindVertexArray(gl, fx.empty)
      Gl.drawArrays(gl, Gl.triangles, 0, 3)
    }
  | Ink => ()
  }
}

/** What is drawn so far, copied to a texture of its size: a screen pass
 * reads it, and the glaze lays the ink from it. The copy reads the
 * multisampled pixels down to one each, so the edges stay smooth. */
let copies = (gl: Gl.t, copy: copy, ~w, ~h) => {
  let drawn = Gl.drawnFramebuffer(gl)
  if copy.size != (w, h) {
    Gl.bindTexture(gl, Gl.texture2d, copy.texture)
    Gl.texImageEmpty(gl, w, h)
    Gl.bindFramebuffer(gl, Gl.drawFramebuffer, Nullable.make(copy.target))
    Gl.framebufferTexture2D(gl, copy.texture)
    copy.size = (w, h)
  }
  Gl.bindFramebuffer(gl, Gl.readFramebuffer, drawn)
  Gl.bindFramebuffer(gl, Gl.drawFramebuffer, Nullable.make(copy.target))
  Gl.blitFramebuffer(gl, 0, 0, w, h, 0, 0, w, h)
  Gl.bindFramebuffer(gl, Gl.drawFramebuffer, drawn)
}

let clears = (gl: Gl.t, ~w, ~h, (r, g, b, a)) => {
  Gl.viewport(gl, 0, 0, w, h)
  Gl.clearColor(gl, r, g, b, a)
  Gl.clearDepth(gl, 1.)
  Gl.clearStencil(gl, 0)
  Gl.clear(gl, Gl.colorBit + Gl.depthBit + Gl.stencilBit)
}

/** The pen's ink alone on a clear ground, with the normal blend, copied to
 * the layer: an opaque stroke covers the strokes under it. */
let drawsLayer = (painter: t, context: context, ~frame, ~w, ~h) => {
  let gl = painter.gl
  let copy = switch context.layer.copy {
  | Some(copy) => copy
  | None => {
      let copy = copyOf(gl)
      context.layer.copy = Some(copy)
      copy
    }
  }
  clears(gl, ~w, ~h, (0., 0., 0., 0.))
  drawsInk(painter, context, ~frame, ~w, ~h)
  copies(gl, copy, ~w, ~h)
}

/** The ink layer laid once over the page, with the glaze's blend. */
let laysLayer = (painter: t, context: context, blend: Effect.blend) =>
  context.layer.copy->Option.forEach(copy => {
    let gl = painter.gl
    Gl.useProgram(gl, context.layer.program)
    Gl.uniform1i(gl, context.layer.image, 0)
    Gl.disable(gl, Gl.depthTest)
    Gl.disable(gl, Gl.stencilTest)
    Gl.enable(gl, Gl.blend)
    blends(gl, Some(blend))
    Gl.activeTexture(gl, Gl.textureUnit0)
    Gl.bindTexture(gl, Gl.texture2d, copy.texture)
    Gl.bindVertexArray(gl, context.fx.empty)
    Gl.drawArrays(gl, Gl.triangles, 0, 3)
  })

/** The pen's ink on the page: its layer with the glaze on a backdrop, or
 * the strokes straight on the canvas. */
let inks = (painter: t, context: context, ~frame, ~w, ~h) =>
  switch Pad.glazes(painter.pad) {
  | Some(blend) => laysLayer(painter, context, blend)
  | None => drawsInk(painter, context, ~frame, ~w, ~h)
  }

/** The ink layer drawn before the page when the page is glazed, and let go
 * when it is not. */
let prepares = (painter: t, context: context, ~frame, ~w, ~h) =>
  switch Pad.glazes(painter.pad) {
  | Some(_) => drawsLayer(painter, context, ~frame, ~w, ~h)
  | None => freesLayer(painter.gl, context.layer)
  }

let now: unit => float = %raw(`() => performance.now() / 1000`)

/** The meshes that changed, sent to the GPU. */
let sendsMeshes = (painter: t, context: context) => {
  let gl = painter.gl
  let ribbons = painter.ribbons
  sendsLines(gl, context.lines, ribbons.lines)
  if painter.areasChanged {
    sends(gl, context.areas, ribbons.areas, ~fromVertex=0, ~fromIndex=0)
    painter.areasChanged = false
  }
  switch painter.live.area {
  | Some(_) => sends(gl, context.liveArea, painter.live.mesh, ~fromVertex=0, ~fromIndex=0)
  | None => sendsLines(gl, context.live, painter.live.lines)
  }
}

/** The paper, or a clear ground with no backdrop, then the backdrop. */
let drawsGround = (painter: t, context: context, ~frame, ~w, ~h) => {
  let gl = painter.gl
  let pad = painter.pad
  let ground = switch pad.backdrop {
  | Some(backdrop) =>
    switch paperOf(context.back, backdrop.paper) {
    | [r, g, b] => (r, g, b, 1.)
    | _ => (1., 1., 1., 1.)
    }
  | None => (0., 0., 0., 0.)
  }
  clears(gl, ~w, ~h, ground)
  switch pad.backdrop {
  | Some(backdrop) => drawsBackdrop(painter, context, backdrop, ~frame, ~w, ~h)
  | None => dropsBackdrop(painter, context)
  }
}

let rec draws = (painter: t) =>
  switch painter.context {
  | Some(context) if !Gl.isContextLost(painter.gl) => {
      let start = clock()
      let gl = painter.gl
      let pad = painter.pad
      sendsMeshes(painter, context)
      let w = Canvas.getWidth(painter.canvas)
      let h = Canvas.getHeight(painter.canvas)
      let frame = viewed(painter)
      prepares(painter, context, ~frame, ~w, ~h)
      drawsGround(painter, context, ~frame, ~w, ~h)
      let passes = pad.effect
      if Effect.animates(passes) {
        let fx = context.fx
        if fx.stale {
          sendsData(painter, fx)
        }
        let time = now()
        passes->Array.forEach(pass =>
          switch pass {
          | Ink => inks(painter, context, ~frame, ~w, ~h)
          | _ =>
            compiledOf(painter, fx, pass)->Option.forEach(compiled => {
              switch pass {
              | Screen(_) => copies(gl, fx.below, ~w, ~h)
              | _ => ()
              }
              Gl.useProgram(gl, compiled.program)
              drawsPass(painter, context, compiled, pass, ~frame, ~w, ~h, ~now=time)
            })
          }
        )
        asks(painter)
      } else {
        inks(painter, context, ~frame, ~w, ~h)
      }
      measures(painter.meter, ~start, ~took=clock() -. start)
    }
  | _ => ()
  }

/** Asks for one frame: several asks in a frame draw once. */
and asks = (painter: t) =>
  if !painter.asked {
    painter.asked = true
    frame(() => {
      painter.asked = false
      draws(painter)
    })
  }

/** A picture of a shot's rectangle: the ground and the ink drawn again
 * off screen, with no effect, as a PNG in base64. */
let shoots = (painter: t, shot: Pad.shot): option<string> =>
  switch painter.context {
  | Some(context) if !Gl.isContextLost(painter.gl) =>
    Gl.offscreen(painter.gl, shot.w, shot.h)->Option.map(off => {
      sendsMeshes(painter, context)
      let frame = {x: shot.x, y: shot.y, k: shot.k}
      off.binds()
      prepares(painter, context, ~frame, ~w=shot.w, ~h=shot.h)
      drawsGround(painter, context, ~frame, ~w=shot.w, ~h=shot.h)
      inks(painter, context, ~frame, ~w=shot.w, ~h=shot.h)
      let picture = off.reads()
      asks(painter)
      picture
    })
  | _ => None
  }

/** Follows the strokes, or builds them all again for a new look. */
let syncsStrokes = (painter: t, ~again) => {
  let pad = painter.pad
  let ribbons = painter.ribbons
  if again {
    painter.context->Option.forEach(context => context.fx.stale = true)
    Ribbons.builds(ribbons, pad.strokes, ~settings=pad.settings, ~looks=looks(pad))
    painter.areasChanged = true
  } else {
    painter.context->Option.forEach(context => context.fx.stale = true)
    let shapes = ribbons.shapes->Array.length
    switch Ribbons.syncs(ribbons, pad.strokes, ~settings=pad.settings, ~looks=looks(pad)) {
    | Same => ()
    | Appended => painter.areasChanged = painter.areasChanged || ribbons.shapes->Array.length != shapes
    | Built => {
            painter.areasChanged = true
      }
    }
  }
  asks(painter)
}

/** A canvas whose size is set, even to the same size, makes its pixels
 * again: only a new size is set. */
let resizes = (painter: t) => {
  let box = painter.canvas->Browser.rect
  painter.ratio = Canvas.devicePixelRatio()
  let w = Math.ceil(box.width *. painter.ratio)->Float.toInt
  let h = Math.ceil(box.height *. painter.ratio)->Float.toInt
  if w != Canvas.getWidth(painter.canvas) || h != Canvas.getHeight(painter.canvas) {
    Canvas.setWidth(painter.canvas, w)
    Canvas.setHeight(painter.canvas, h)
  }
  draws(painter)
}

let listens: (Dom.element, string, unit => unit) => (unit => unit) = %raw(`(element, name, callback) => {
  const heard = event => { event.preventDefault(); callback() }
  element.addEventListener(name, heard)
  return () => element.removeEventListener(name, heard)
}`)

/** The painter, or none where the browser has no WebGL2. */
let make = (pad: Pad.t, ~host, ~canvas, ~meter=meterOf()): option<t> =>
  Gl.context(
    canvas,
    {"antialias": true, "alpha": true, "premultipliedAlpha": true, "depth": true, "stencil": true},
  )->Option.map(gl => {
    let painter = {
      pad,
      meter,
      host,
      canvas,
      gl,
      context: None,
      ribbons: Ribbons.make(),
      live: Ribbons.live(),
      areasChanged: true,
      seen: [],
      ratio: 1.,
      asked: false,
      stops: [],
    }
    readsTheme(painter)
    setsUp(painter)
    syncsStrokes(painter, ~again=true)
    pad.shoots = Some(shot => shoots(painter, shot))
    let dark = () => Canvas.setClass(host, "scribble__ink--dark", pad.theme == "dark")
    dark()
    painter.stops = [
      Tilia.watch(() => pad.strokes, _ => syncsStrokes(painter, ~again=false)),
      Tilia.watch(() => (pad.theme, pad.tokens, pad.settings), _ => {
        dark()
        syncsStrokes(painter, ~again=true)
      }),
      Tilia.watch(() => (pad.live, pad.points, pad.tail, pad.theme, pad.tokens, pad.settings), _ => {
        // A stroke the pen writes now keeps the times of its points.
        pad.live->Option.forEach(live => painter.ribbons.fresh->Set.add(live.id))
        Ribbons.lives(
          painter.live,
          pad.live,
          ~tail=pad.tail,
          ~looks=looks(pad),
          ~normal=pad.settings.normal,
          ~seed=pad.strokes->Array.length,
        )
        painter.context->Option.forEach(context => context.fx.stale = true)
        asks(painter)
      }),
      Tilia.watch(() => (pad.effect, pad.host), _ => asks(painter)),
      Tilia.watch(() => (pad.backdrop, pad.glaze), _ => asks(painter)),
      Tilia.watch(() => (pad.view, pad.hand, pad.moved, pad.selection), _ => asks(painter)),
      Canvas.resizes(host, () => resizes(painter)),
      // The app may set the page's theme after the pad heard of it.
      Canvas.themeChanges(() => readsTheme(painter)),
      listens(canvas, "webglcontextlost", () => ()),
      listens(canvas, "webglcontextrestored", () => {
        setsUp(painter)
        draws(painter)
      }),
    ]
    painter
  })

let dispose = (painter: t) => {
  painter.pad.shoots = None
  painter.stops->Array.forEach(stop => stop())
  painter.context->Option.forEach(context => freesLayer(painter.gl, context.layer))
  Gl.releases(painter.gl)
  Canvas.setWidth(painter.canvas, 1)
  Canvas.setHeight(painter.canvas, 1)
}
