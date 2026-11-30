// The few WebGL2 calls the painter needs, typed.

type t
type shader
type program
type buffer
type vao
type location

/** A WebGL2 context, or none where the browser has no WebGL2. */
let context: (Dom.element, {..}) => option<t> = %raw(`(canvas, options) => canvas.getContext("webgl2", options) ?? undefined`)

@send external createShader: (t, int) => shader = "createShader"
@send external shaderSource: (t, shader, string) => unit = "shaderSource"
@send external compileShader: (t, shader) => unit = "compileShader"
@send external shaderOk: (t, shader, @as(35713) _) => bool = "getShaderParameter"
@send external shaderLog: (t, shader) => string = "getShaderInfoLog"
@send external createProgram: t => program = "createProgram"
@send external attachShader: (t, program, shader) => unit = "attachShader"
@send external bindAttribLocation: (t, program, int, string) => unit = "bindAttribLocation"
@send external linkProgram: (t, program) => unit = "linkProgram"
@send external programOk: (t, program, @as(35714) _) => bool = "getProgramParameter"
@send external programLog: (t, program) => string = "getProgramInfoLog"
@send external useProgram: (t, program) => unit = "useProgram"
@send external uniformLocation: (t, program, string) => location = "getUniformLocation"
@send external uniform1f: (t, location, float) => unit = "uniform1f"
@send external uniform2f: (t, location, float, float) => unit = "uniform2f"

@send external createBuffer: t => buffer = "createBuffer"
@send external bindBuffer: (t, int, buffer) => unit = "bindBuffer"
@send external bufferSize: (t, int, int, int) => unit = "bufferData"
@send external bufferSubData: (t, int, int, 'data, int, int) => unit = "bufferSubData"
@send external createVertexArray: t => vao = "createVertexArray"
@send external bindVertexArray: (t, vao) => unit = "bindVertexArray"
@send external enableAttrib: (t, int) => unit = "enableVertexAttribArray"
@send
external attribPointer: (t, int, int, int, bool, int, int) => unit = "vertexAttribPointer"

@send external viewport: (t, int, int, int, int) => unit = "viewport"
@send external clearColor: (t, float, float, float, float) => unit = "clearColor"
@send external clearDepth: (t, float) => unit = "clearDepth"
@send external clear: (t, int) => unit = "clear"
@send external enable: (t, int) => unit = "enable"
@send external depthFunc: (t, int) => unit = "depthFunc"
@send external disable: (t, int) => unit = "disable"
@send external depthMask: (t, bool) => unit = "depthMask"
@send external colorMask: (t, bool, bool, bool, bool) => unit = "colorMask"
@send external clearStencil: (t, int) => unit = "clearStencil"
@send external stencilFunc: (t, int, int, int) => unit = "stencilFunc"
@send external stencilOp: (t, int, int, int) => unit = "stencilOp"
@send external blendFunc: (t, int, int) => unit = "blendFunc"
@send external drawElements: (t, int, int, int, int) => unit = "drawElements"
@send external isContextLost: t => bool = "isContextLost"
@send external sampleCount: (t, @as(32937) _) => int = "getParameter"

type texture
type framebuffer
@send external createTexture: t => texture = "createTexture"
@send external bindTexture: (t, int, texture) => unit = "bindTexture"
@send external texParameteri: (t, int, int, int) => unit = "texParameteri"
@send external activeTexture: (t, int) => unit = "activeTexture"
@send
external texImageFloats: (t, @as(0x0DE1) _, @as(0) _, @as(0x8814) _, int, int, @as(0) _, @as(0x1908) _, @as(0x1406) _, Float32Array.t) => unit = "texImage2D"
/** Floats into a part of an RGBA32F texture. */
@send
external texSubFloats: (t, @as(0x0DE1) _, @as(0) _, int, int, int, int, @as(0x1908) _, @as(0x1406) _, Float32Array.t) => unit = "texSubImage2D"
@send
external texImageEmpty: (t, @as(0x0DE1) _, @as(0) _, @as(0x8058) _, int, int, @as(0) _, @as(0x1908) _, @as(0x1401) _, @as(json`null`) _) => unit = "texImage2D"
@send external uniform1i: (t, location, int) => unit = "uniform1i"
@send external uniform3f: (t, location, float, float, float) => unit = "uniform3f"
@send external createFramebuffer: t => framebuffer = "createFramebuffer"
@send external bindFramebuffer: (t, int, Nullable.t<framebuffer>) => unit = "bindFramebuffer"
@send
external framebufferTexture2D: (t, @as(0x8D40) _, @as(0x8CE0) _, @as(0x0DE1) _, texture, @as(0) _) => unit = "framebufferTexture2D"
@send
external blitFramebuffer: (t, int, int, int, int, int, int, int, int, @as(0x4000) _, @as(0x2600) _) => unit = "blitFramebuffer"
@send external drawArrays: (t, int, int, int) => unit = "drawArrays"
@send external drawArraysInstanced: (t, int, int, int, int) => unit = "drawArraysInstanced"
@send external deleteProgram: (t, program) => unit = "deleteProgram"
@send external deleteTexture: (t, texture) => unit = "deleteTexture"
@send external deleteFramebuffer: (t, framebuffer) => unit = "deleteFramebuffer"
/** The framebuffer drawn into now: null for the canvas. */
@send external drawnFramebuffer: (t, @as(0x8CA6) _) => Nullable.t<framebuffer> = "getParameter"
@send external uniform4f: (t, location, float, float, float, float) => unit = "uniform4f"
@send external pixelStorei: (t, int, bool) => unit = "pixelStorei"
@send external generateMipmap: (t, @as(0x0DE1) _) => unit = "generateMipmap"
/** An image as an RGBA texture of bytes. */
@send
external texImageOf: (t, @as(0x0DE1) _, @as(0) _, @as(0x1908) _, @as(0x1908) _, @as(0x1401) _, 'image) => unit = "texImage2D"

let texture2d = 0x0DE1
let textureUnit0 = 0x84C0
let minFilter = 0x2801
let magFilter = 0x2800
let wrapS = 0x2802
let wrapT = 0x2803
let nearest = 0x2600
let linear = 0x2601
let linearMipmapLinear = 0x2703
let unpackPremultiply = 0x9241
let clampToEdge = 0x812F
let readFramebuffer = 0x8CA8
let drawFramebuffer = 0x8CA9
let triangleStrip = 5
let dstColor = 0x0306
let oneMinusSrcColor = 0x0301

/** Gives the context's memory back at once, not when the page is
 * collected. */
let releases: t => unit = %raw(`gl => {
  const lose = gl.getExtension("WEBGL_lose_context")
  if (lose) lose.loseContext()
}`)

let arrayBuffer = 0x8892
let elementBuffer = 0x8893
let dynamicDraw = 0x88E8
let float = 0x1406
let unsignedByte = 0x1401
let unsignedInt = 0x1405
let triangles = 4
let depthTest = 0x0B71
let blend = 0x0BE2
let less = 0x0201
let colorBit = 0x4000
let depthBit = 0x0100
let stencilBit = 0x0400
let stencilTest = 0x0B90
let always = 0x0207
let notEqual = 0x0205
let keep = 0x1E00
let invert = 0x150A
let zero = 0
let one = 1
let oneMinusSrcAlpha = 0x0303
let vertexShader = 0x8B31
let fragmentShader = 0x8B30

/** A program from two sources, with the attributes at fixed places. */
let program = (gl: t, ~vertex, ~fragment, ~attributes: array<string>) => {
  let compiled = (kind, source) => {
    let shader = createShader(gl, kind)
    shaderSource(gl, shader, source)
    compileShader(gl, shader)
    if !shaderOk(gl, shader) {
      JsError.throwWithMessage(shaderLog(gl, shader))
    }
    shader
  }
  let made = createProgram(gl)
  attachShader(gl, made, compiled(vertexShader, vertex))
  attachShader(gl, made, compiled(fragmentShader, fragment))
  attributes->Array.forEachWithIndex((name, index) => bindAttribLocation(gl, made, index, name))
  linkProgram(gl, made)
  if !programOk(gl, made) {
    JsError.throwWithMessage(programLog(gl, made))
  }
  made
}

/** A place to draw off screen, with depth, stencil and the screen's
 * smoothing. `binds` makes it the target. `reads` gives its pixels as a PNG
 * in base64, puts the screen back as the target and frees the place. None
 * when the GPU refuses the size. */
type offscreen = {binds: unit => unit, reads: unit => string}

let offscreen: (t, int, int) => option<offscreen> = %raw(`(gl, w, h) => {
  if (w < 1 || h < 1 || Math.max(w, h) > gl.getParameter(gl.MAX_RENDERBUFFER_SIZE)) return undefined
  const samples = Math.min(4, gl.getParameter(gl.MAX_SAMPLES))
  const store = (format, attachment, count) => {
    const buffer = gl.createRenderbuffer()
    gl.bindRenderbuffer(gl.RENDERBUFFER, buffer)
    if (count > 0) gl.renderbufferStorageMultisample(gl.RENDERBUFFER, count, format, w, h)
    else gl.renderbufferStorage(gl.RENDERBUFFER, format, w, h)
    gl.framebufferRenderbuffer(gl.FRAMEBUFFER, attachment, gl.RENDERBUFFER, buffer)
    return buffer
  }
  const drawn = gl.createFramebuffer()
  gl.bindFramebuffer(gl.FRAMEBUFFER, drawn)
  const buffers = [
    store(gl.RGBA8, gl.COLOR_ATTACHMENT0, samples),
    store(gl.DEPTH24_STENCIL8, gl.DEPTH_STENCIL_ATTACHMENT, samples),
  ]
  const drawnOk = gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE
  const flat = gl.createFramebuffer()
  gl.bindFramebuffer(gl.FRAMEBUFFER, flat)
  buffers.push(store(gl.RGBA8, gl.COLOR_ATTACHMENT0, 0))
  const flatOk = gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE
  gl.bindFramebuffer(gl.FRAMEBUFFER, null)
  const frees = () => {
    gl.bindFramebuffer(gl.FRAMEBUFFER, null)
    gl.bindRenderbuffer(gl.RENDERBUFFER, null)
    buffers.forEach(buffer => gl.deleteRenderbuffer(buffer))
    gl.deleteFramebuffer(drawn)
    gl.deleteFramebuffer(flat)
  }
  if (!drawnOk || !flatOk) {
    frees()
    return undefined
  }
  return {
    binds: () => gl.bindFramebuffer(gl.FRAMEBUFFER, drawn),
    reads: () => {
      gl.bindFramebuffer(gl.READ_FRAMEBUFFER, drawn)
      gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, flat)
      gl.blitFramebuffer(0, 0, w, h, 0, 0, w, h, gl.COLOR_BUFFER_BIT, gl.NEAREST)
      gl.bindFramebuffer(gl.FRAMEBUFFER, flat)
      const pixels = new Uint8Array(w * h * 4)
      gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, pixels)
      frees()
      // The GPU's rows start at the bottom, and its colors are multiplied
      // by their alpha: a canvas wants neither.
      const image = new ImageData(w, h)
      for (let row = 0; row < h; row++) {
        const from = (h - 1 - row) * w * 4
        const to = row * w * 4
        for (let i = 0; i < w * 4; i += 4) {
          const a = pixels[from + i + 3]
          const k = a > 0 && a < 255 ? 255 / a : 1
          image.data[to + i] = pixels[from + i] * k
          image.data[to + i + 1] = pixels[from + i + 1] * k
          image.data[to + i + 2] = pixels[from + i + 2] * k
          image.data[to + i + 3] = a
        }
      }
      const canvas = document.createElement("canvas")
      canvas.width = w
      canvas.height = h
      canvas.getContext("2d").putImageData(image, 0, 0)
      return canvas.toDataURL("image/png").split(",")[1]
    },
  }
}`)
