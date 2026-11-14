// Paints the ink with the GPU, as the Pen page's Painting part says. One
// canvas the size of the view, with 4 samples to a pixel, draws all the ink
// at each frame: the paint areas through the stencil, the finished lines in
// one call, the strokes that move at the finger's offset, and the live
// stroke. A pan or a zoom changes two uniforms. The painter watches the pad
// and owns the canvas and its context.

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
out vec4 v_color;
void main() {
  vec2 pad = a_center + u_offset + a_dir * abs(a_side) * a_half;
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

let frame: (unit => unit) => unit = %raw(`callback => requestAnimationFrame(() => callback())`)

/** A mesh on the GPU: its vertex array, its buffers and their sizes. */
type gpu = {vao: Gl.vao, vbo: Gl.buffer, ibo: Gl.buffer, mutable vbytes: int, mutable ibytes: int}

type uniforms = {origin: Gl.location, k: Gl.location, size: Gl.location, offset: Gl.location}

type context = {program: Gl.program, u: uniforms, lines: gpu, areas: gpu, live: gpu}

type t = {
  pad: Pad.t,
  host: Dom.element,
  canvas: Dom.element,
  gl: Gl.t,
  mutable context: option<context>,
  ribbons: Ribbons.t,
  live: Ribbons.live,
  /** The vertices and indices of the finished lines already on the GPU. */
  mutable sent: (int, int),
  /** The areas changed since they were last sent. */
  mutable areasChanged: bool,
  mutable ratio: float,
  mutable asked: bool,
  mutable stops: array<unit => unit>,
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

let setsUp = (painter: t) => {
  let gl = painter.gl
  let program = Gl.program(gl, ~vertex, ~fragment, ~attributes)
  let at = name => Gl.uniformLocation(gl, program, name)
  painter.context = Some({
    program,
    u: {origin: at("u_origin"), k: at("u_k"), size: at("u_size"), offset: at("u_offset")},
    lines: gpuOf(gl),
    areas: gpuOf(gl),
    live: gpuOf(gl),
  })
  painter.sent = (0, 0)
  painter.areasChanged = true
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

let draws = (painter: t) =>
  switch painter.context {
  | Some(context) if !Gl.isContextLost(painter.gl) => {
      let gl = painter.gl
      let pad = painter.pad
      let ribbons = painter.ribbons
      let (vertices, indices) = painter.sent
      sends(gl, context.lines, ribbons.lines, ~fromVertex=vertices, ~fromIndex=indices)
      painter.sent = (ribbons.lines.vertices, ribbons.lines.count)
      if painter.areasChanged {
        sends(gl, context.areas, ribbons.areas, ~fromVertex=0, ~fromIndex=0)
        painter.areasChanged = false
      }
      sends(gl, context.live, painter.live.mesh, ~fromVertex=0, ~fromIndex=0)
      let w = Canvas.getWidth(painter.canvas)
      let h = Canvas.getHeight(painter.canvas)
      let view = pad.view
      let u = context.u
      Gl.viewport(gl, 0, 0, w, h)
      Gl.clearColor(gl, 0., 0., 0., 0.)
      Gl.clearDepth(gl, 1.)
      Gl.clearStencil(gl, 0)
      Gl.clear(gl, Gl.colorBit + Gl.depthBit + Gl.stencilBit)
      Gl.useProgram(gl, context.program)
      Gl.uniform2f(gl, u.origin, view.x, view.y)
      Gl.uniform1f(gl, u.k, view.zoom *. painter.ratio)
      Gl.uniform2f(gl, u.size, Int.toFloat(w), Int.toFloat(h))
      Gl.uniform2f(gl, u.offset, 0., 0.)
      Gl.enable(gl, Gl.blend)
      Gl.blendFunc(gl, Gl.one, Gl.oneMinusSrcAlpha)
      let moving = pad.hand == Moving ? pad.selection : []
      let offset = (id: string) =>
        moving->Array.includes(id)
          ? Gl.uniform2f(gl, u.offset, pad.moved.x, pad.moved.y)
          : Gl.uniform2f(gl, u.offset, 0., 0.)
      // The paint areas, behind every line.
      Gl.disable(gl, Gl.depthTest)
      Gl.enable(gl, Gl.stencilTest)
      Gl.bindVertexArray(gl, context.areas.vao)
      ribbons.shapes->Array.forEach(((id, area)) => {
        offset(id)
        drawsArea(gl, area)
      })
      Gl.disable(gl, Gl.stencilTest)
      // The finished lines: each pixel of a stroke is written once.
      Gl.uniform2f(gl, u.offset, 0., 0.)
      Gl.enable(gl, Gl.depthTest)
      Gl.depthFunc(gl, Gl.less)
      Gl.bindVertexArray(gl, context.lines.vao)
      let (still, moves) = Ribbons.parts(ribbons, ~moving)
      still->Array.forEach(part => draw(gl, part))
      if moves != [] {
        Gl.clear(gl, Gl.depthBit)
        Gl.uniform2f(gl, u.offset, pad.moved.x, pad.moved.y)
        moves->Array.forEach(part => draw(gl, part))
        Gl.uniform2f(gl, u.offset, 0., 0.)
      }
      // The live stroke, on top.
      Gl.bindVertexArray(gl, context.live.vao)
      switch painter.live.area {
      | Some(area) => {
          Gl.disable(gl, Gl.depthTest)
          Gl.enable(gl, Gl.stencilTest)
          drawsArea(gl, area)
          Gl.disable(gl, Gl.stencilTest)
        }
      | None => draw(gl, (0, painter.live.mesh.count))
      }
    }
  | _ => ()
  }

/** Asks for one frame: several asks in a frame draw once. */
let asks = (painter: t) =>
  if !painter.asked {
    painter.asked = true
    frame(() => {
      painter.asked = false
      draws(painter)
    })
  }

/** Follows the strokes, or builds them all again for a new look. */
let syncsStrokes = (painter: t, ~again) => {
  let pad = painter.pad
  let ribbons = painter.ribbons
  if again {
    Ribbons.builds(ribbons, pad.strokes, ~settings=pad.settings, ~looks=looks(pad))
    painter.sent = (0, 0)
    painter.areasChanged = true
  } else {
    let shapes = ribbons.shapes->Array.length
    switch Ribbons.syncs(ribbons, pad.strokes, ~settings=pad.settings, ~looks=looks(pad)) {
    | Same => ()
    | Appended => painter.areasChanged = painter.areasChanged || ribbons.shapes->Array.length != shapes
    | Built => {
        painter.sent = (0, 0)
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
let make = (pad: Pad.t, ~host, ~canvas): option<t> =>
  Gl.context(
    canvas,
    {"antialias": true, "alpha": true, "premultipliedAlpha": true, "depth": true, "stencil": true},
  )->Option.map(gl => {
    let painter = {
      pad,
      host,
      canvas,
      gl,
      context: None,
      ribbons: Ribbons.make(),
      live: Ribbons.live(),
      sent: (0, 0),
      areasChanged: true,
      ratio: 1.,
      asked: false,
      stops: [],
    }
    readsTheme(painter)
    setsUp(painter)
    syncsStrokes(painter, ~again=true)
    let dark = () => Canvas.setClass(host, "scribble__ink--dark", pad.theme == "dark")
    dark()
    painter.stops = [
      Tilia.watch(() => pad.strokes, _ => syncsStrokes(painter, ~again=false)),
      Tilia.watch(() => (pad.theme, pad.tokens, pad.settings), _ => {
        dark()
        syncsStrokes(painter, ~again=true)
      }),
      Tilia.watch(() => (pad.live, pad.points, pad.tail, pad.theme, pad.tokens, pad.settings), _ => {
        Ribbons.lives(painter.live, pad.live, ~tail=pad.tail, ~looks=looks(pad))
        asks(painter)
      }),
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
  painter.stops->Array.forEach(stop => stop())
  Gl.releases(painter.gl)
  Canvas.setWidth(painter.canvas, 1)
  Canvas.setHeight(painter.canvas, 1)
}
