// Shader effects on the ink, drawn in each element ".shaders" of the page:
// the prototype of the Pen page's proposal. An effect is a list of passes,
// drawn in order. A ribbon pass draws the strokes' mesh, grown or not, with
// a hook in the vertex stage and one in the fragment stage. A particles
// pass draws instanced quads: its vertex hook moves each particle with its
// own physics, from the time and the written points, so nothing runs on the
// CPU. A screen pass reads all that the passes before it drew, as a
// texture, and draws the whole pad again. A finger, the pen or the mouse
// writes more strokes on a card.

const WIDTH = 720
const HEIGHT = 220

// What every stage reads: the clock, the pad, the written points and the
// strokes, and some noise.
const COMMON = `
uniform float u_time;
uniform float u_start;
uniform vec2 u_size;
uniform float u_k;
uniform float u_grow;
uniform vec3 u_pointer;
uniform int u_pointCount;
uniform int u_strokeCount;
uniform highp sampler2D u_points;
uniform highp sampler2D u_strokes;

// A written point: x, y, the time it was written, and its stroke's number,
// in the order they were written.
vec4 point(int i) {
  return texelFetch(u_points, ivec2(i % 1024, i / 1024), 0);
}

// The last point written at or before the time t.
vec4 pointAt(float t) {
  int low = 0;
  int high = u_pointCount - 1;
  for (int step = 0; step < 24; step++) {
    if (low >= high) break;
    int middle = (low + high + 1) / 2;
    if (point(middle).z <= t) low = middle; else high = middle - 1;
  }
  return point(low);
}

// A stroke: its length, the times of its first and last points, and the
// host's tag.
vec4 stroke(float seed) {
  int i = int(seed + 0.5);
  return texelFetch(u_strokes, ivec2(i % 1024, i / 1024), 0);
}

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
  float sum = 0.0;
  float amp = 0.5;
  for (int i = 0; i < 4; i++) {
    sum += amp * noise(p);
    p *= 2.03;
    amp *= 0.5;
  }
  return sum;
}

struct Ink {
  vec2 center;
  vec2 normal;
  vec2 at;
  float along;
  float total;
  float across;
  float dist;
  float width;
  float seed;
  float born;
  vec4 color;
};

struct Spark {
  vec2 at;
  float size;
  float life;
  vec4 color;
  float id;
};

Spark none(int id) {
  return Spark(vec2(0.0), 0.0, 0.0, vec4(0.0), float(id));
}
`

const VERTEX_HEAD = `#version 300 es
precision highp float;
precision highp int;
${COMMON}
vec4 clipOf(vec2 at) {
  vec2 clip = at * u_k / u_size * 2.0 - 1.0;
  return vec4(clip.x, -clip.y, 0.0, 1.0);
}
`

const FRAGMENT_HEAD = `#version 300 es
precision highp float;
precision highp int;
${COMMON}
out vec4 color;
`

const RIBBON_VARYINGS = ["vec2 center", "vec2 normal", "vec2 at", "float along", "float total", "float side", "float width", "float seed", "float born", "vec4 color"]

const ribbonVertex = hook => `${VERTEX_HEAD}
in vec2 a_center;
in vec2 a_normal;
in vec2 a_dir;
in float a_side;
in float a_width;
in float a_along;
in float a_total;
in float a_seed;
in float a_born;
in vec4 a_color;
${RIBBON_VARYINGS.map(v => `out ${v.replace(" ", " v_")};`).join("\n")}
${hook ?? "void vertex(inout Ink k) {}"}
void main() {
  Ink k = Ink(a_center, a_normal, a_center + a_dir * abs(a_side) * (a_width + u_grow), a_along, a_total, a_side, 0.0, a_width, a_seed, a_born, a_color);
  vertex(k);
  gl_Position = clipOf(k.at);
  // Each stroke at its own depth: a pixel is painted once for each stroke,
  // where its ribbon overlaps itself.
  gl_Position.z = 1.0 - (k.seed + 1.0) * 0.0002;
  v_center = k.center;
  v_normal = k.normal;
  v_at = k.at;
  v_along = k.along;
  v_total = k.total;
  v_side = k.across;
  v_width = k.width;
  v_seed = k.seed;
  v_born = k.born;
  v_color = k.color;
}`

const ribbonFragment = hook => `${FRAGMENT_HEAD}
${RIBBON_VARYINGS.map(v => `in ${v.replace(" ", " v_")};`).join("\n")}
${hook ?? "vec4 fragment(Ink k) { return k.color; }"}
void main() {
  float r = abs(v_side) * (v_width + u_grow);
  Ink k = Ink(v_center, v_normal, v_at, v_along, v_total, v_side, max(r - v_width, 0.0), v_width, v_seed, v_born, v_color);
  vec4 c = fragment(k);
  c.a = clamp(c.a, 0.0, 1.0);
  color = vec4(c.rgb * c.a, c.a);
}`

const particlesVertex = hook => `${VERTEX_HEAD}
out vec2 v_uv;
out vec2 v_at;
out float v_size;
out float v_life;
out vec4 v_color;
out float v_id;
${hook}
void main() {
  Spark s = spark(gl_InstanceID);
  vec2 corner = vec2(float(gl_VertexID & 1), float(gl_VertexID >> 1)) * 2.0 - 1.0;
  gl_Position = s.life > 0.0 ? clipOf(s.at + corner * s.size) : vec4(2.0, 2.0, 2.0, 1.0);
  v_uv = corner;
  v_at = s.at;
  v_size = s.size;
  v_life = s.life;
  v_color = s.color;
  v_id = s.id;
}`

const particlesFragment = hook => `${FRAGMENT_HEAD}
in vec2 v_uv;
in vec2 v_at;
in float v_size;
in float v_life;
in vec4 v_color;
in float v_id;
${hook ?? "vec4 fragment(Spark s, vec2 uv) { return vec4(s.color.rgb, s.color.a * smoothstep(1.0, 0.0, length(uv))); }"}
void main() {
  vec4 c = fragment(Spark(v_at, v_size, v_life, v_color, v_id), v_uv);
  c.a = clamp(c.a, 0.0, 1.0);
  color = vec4(c.rgb * c.a, c.a);
}`

const screenVertex = `${VERTEX_HEAD}
out vec2 v_at;
void main() {
  vec2 clip = vec2(float((gl_VertexID & 1) * 4 - 1), float((gl_VertexID >> 1) * 4 - 1));
  gl_Position = vec4(clip, 0.0, 1.0);
  v_at = vec2(clip.x + 1.0, 1.0 - clip.y) * 0.5 * u_size / u_k;
}`

// The screen hook reads `below`, premultiplied, and returns a premultiplied
// color.
const screenFragment = hook => `${FRAGMENT_HEAD}
uniform sampler2D u_below;
in vec2 v_at;
vec4 below(vec2 at) {
  vec2 uv = at * u_k / u_size;
  return texture(u_below, vec2(uv.x, 1.0 - uv.y));
}
${hook}
void main() {
  color = fragment(v_at);
}`

const EFFECTS = [
  {
    name: "Field",
    note: "For the teacher's check. Around the strokes the host tagged, the formula here, level lines of the distance to the ink move outward, bent by noise. A light reads each stroke in its turn.",
    ink: [0.11, 0.11, 0.13, 1],
    passes: [
      {
        kind: "ribbon",
        grow: 34,
        fragment: `
const vec3 violet = vec3(0.36, 0.27, 0.86);
const vec3 teal = vec3(0.02, 0.55, 0.55);

vec4 fragment(Ink k) {
  // Only the strokes the host tagged.
  if (stroke(k.seed).w < 0.5) return vec4(0.0);
  float age = u_time - u_start;
  float warp = 6.0 * fbm(k.at * 0.025 + vec2(0.0, u_time * 0.15));
  float phase = (k.dist + warp) / 7.0 - age * 0.9;
  float line = smoothstep(0.1, 0.03, abs(fract(phase) - 0.5));
  float reach = 1.0 - smoothstep(u_grow * 0.35, u_grow, k.dist);
  float rise = smoothstep(0.0, 1.5, age);
  vec3 hue = mix(violet, teal, 0.5 + 0.5 * sin(k.along * 0.02 - u_time * 1.3 + k.seed));
  // The reading light runs along each stroke in its turn.
  float head = mod(age * 260.0 - k.seed * 70.0, 1400.0) - 60.0;
  float glow = exp(-pow((k.along - head) / 40.0, 2.0)) * (1.0 - smoothstep(0.0, 16.0, k.dist));
  return vec4(hue, (line * 0.5 + glow * 0.35) * reach * rise);
}`,
      },
      {
        kind: "ribbon",
        fragment: `
vec4 fragment(Ink k) {
  float age = u_time - u_start;
  float head = mod(age * 260.0 - k.seed * 70.0, 1400.0) - 60.0;
  float light = exp(-pow((k.along - head) / 40.0, 2.0)) * stroke(k.seed).w;
  return vec4(mix(k.color.rgb, vec3(0.36, 0.27, 0.86), light * 0.8), k.color.a);
}`,
      },
    ],
  },
  {
    name: "String",
    note: "A vertex hook. Each stroke vibrates like a plucked string, fixed at both ends.",
    ink: [0.11, 0.11, 0.13, 1],
    passes: [
      {
        kind: "ribbon",
        vertex: `
void vertex(inout Ink k) {
  float age = u_time - u_start;
  // Fixed at both ends: the sine of the place along the stroke.
  float ends = sin(3.14159 * k.along / max(k.total, 1.0));
  float wave = sin(k.along * 0.07 - u_time * 6.0 + k.seed) * ends;
  // The pluck fades, then comes again every 4 seconds.
  float pluck = 6.0 * exp(-mod(age, 4.0) * 1.2);
  k.at += k.normal * wave * pluck;
}`,
      },
    ],
  },
  {
    name: "Orbit",
    note: "A sine runs around each stroke, at a distance that breathes. Where two strokes meet, their orbits cross.",
    ink: [0.11, 0.11, 0.13, 1],
    passes: [
      {
        kind: "ribbon",
        grow: 16,
        fragment: `
vec4 fragment(Ink k) {
  float age = u_time - u_start;
  float target = 5.0 + 4.0 * sin(k.along * 0.09 - u_time * 4.0 + k.seed * 1.7);
  float line = smoothstep(1.4, 0.3, abs(k.dist - target));
  float side = step(0.0, k.across) * 2.0 - 1.0;
  float flip = step(0.0, sin(k.along * 0.045 + side * 1.5708 - u_time * 2.0));
  vec3 hue = mix(vec3(0.85, 0.25, 0.35), vec3(0.15, 0.4, 0.9), flip);
  return vec4(hue, line * 0.8 * smoothstep(0.0, 0.8, age));
}`,
      },
      {kind: "ribbon"},
    ],
  },
  {
    name: "Sparks",
    note: "The line is written again. Sparks fly from the fresh ink, fall, and bounce on the rule. Each particle is a pure function of its number and the time.",
    replay: true,
    ink: [0.11, 0.11, 0.13, 1],
    passes: [
      {
        kind: "ribbon",
        fragment: `
vec4 fragment(Ink k) {
  float since = u_time - k.born;
  if (since < 0.0) return vec4(0.0);
  return vec4(mix(k.color.rgb, vec3(1.0, 0.5, 0.08), exp(-since * 2.5)), k.color.a);
}`,
      },
      {
        kind: "particles",
        count: 2400,
        vertex: `
Spark spark(int id) {
  float f = float(id);
  // Each particle is thrown again every second, at its own phase, from the
  // point the pen wrote then.
  float phase = hash(vec2(f, 1.7));
  float thrown = floor(u_time - phase) + phase;
  float t = u_time - thrown;
  vec4 p = pointAt(thrown);
  float life = 0.35 + 0.6 * hash(vec2(f, 3.1));
  // No spark while the pen does not write.
  if (thrown < p.z || thrown - p.z > 0.04 || t > life) return none(id);
  // Thrown up and sideways, then gravity.
  vec2 v = vec2(hash(vec2(f, 5.0)) - 0.5, -hash(vec2(f, 7.0))) * vec2(320.0, 280.0);
  vec2 g = vec2(0.0, 900.0);
  vec2 at = p.xy + v * t + 0.5 * g * t * t;
  // A bounce on the rule, with some of the speed lost.
  float rule = 200.0;
  if (at.y > rule) at.y = rule - (at.y - rule) * 0.3;
  float left = 1.0 - t / life;
  vec3 hot = mix(vec3(0.85, 0.12, 0.02), vec3(1.0, 0.62, 0.1), left);
  return Spark(at, 1.0 + 1.6 * left, left, vec4(hot, 0.4 + 0.6 * left), f);
}`,
      },
    ],
  },
  {
    name: "Heat",
    note: "A screen pass. It reads the whole drawing as a texture and bends it like air over a fire, more near the pointer, with a glow.",
    ink: [0.11, 0.11, 0.13, 1],
    passes: [
      {kind: "ribbon"},
      {
        kind: "screen",
        fragment: `
vec4 fragment(vec2 at) {
  // Stronger near the pointer.
  float near = u_pointer.z > 0.0 ? exp(-length(at - u_pointer.xy) / 80.0) : 0.0;
  vec2 flow = vec2(fbm(at * 0.02 + vec2(0.0, u_time * 0.8)), fbm(at * 0.02 - vec2(u_time * 0.6, 0.0))) - 0.47;
  vec2 bent = at + flow * (8.0 + 30.0 * near);
  vec4 ink = below(bent);
  // A glow: the ink around, spread on a ring of taps.
  float around = 0.0;
  for (int i = 0; i < 8; i++) {
    float a = float(i) * 0.785 + u_time;
    around += below(bent + vec2(cos(a), sin(a)) * 7.0).a;
  }
  vec3 heat = vec3(1.0, 0.4, 0.1) * around / 8.0 * 0.45;
  return vec4(ink.rgb + heat * (1.0 - ink.a), max(ink.a, around / 8.0 * 0.45));
}`,
      },
    ],
  },
  {
    name: "Bleed",
    note: "The ink spreads into wet paper, with a ragged edge and a darker ring where it dries. It starts again every 8 seconds.",
    loop: 8,
    ink: [0.1, 0.27, 0.78, 1],
    passes: [
      {
        kind: "ribbon",
        grow: 22,
        fragment: `
vec4 fragment(Ink k) {
  float age = u_time - u_start;
  float spread = u_grow * (1.0 - exp(-age * 0.45));
  float edge = spread * (0.55 + 0.55 * fbm(k.at * 0.045 + k.seed));
  float wet = smoothstep(edge, edge - 5.0, k.dist);
  float ring = smoothstep(2.5, 0.0, abs(k.dist - edge + 1.2)) * step(1.0, edge);
  return vec4(mix(k.color.rgb, vec3(1.0), 0.3), wet * 0.2 + ring * 0.3);
}`,
      },
      {kind: "ribbon"},
    ],
  },
]

// The written line: "∫ sin x dx = 0", then the graph of a sine, and a rule
// under it, in the card's units. The host tags the formula: tag 1.
const LINE = [
  [[[92, 40], [82, 30], [72, 45], [68, 100], [62, 155], [52, 170], [42, 160]], 1],
  [[[124, 118], [112, 111], [102, 117], [108, 128], [120, 134], [116, 146], [98, 143]], 1],
  [[[137, 120], [137, 146]], 1],
  [[[137, 101], [138, 103]], 1],
  [[[154, 146], [154, 121], [162, 116], [172, 122], [172, 146]], 1],
  [[[196, 118], [223, 148]], 1],
  [[[223, 118], [194, 149]], 1],
  [[[272, 128], [259, 121], [249, 132], [255, 146], [268, 141], [273, 128], [275, 95], [276, 148]], 1],
  [[[288, 118], [313, 148]], 1],
  [[[313, 118], [286, 149]], 1],
  [[[346, 122], [386, 121]], 1],
  [[[346, 140], [387, 140]], 1],
  [ellipse(432, 130, 16, 23), 1],
  [sine(480, 690, 128, 34), 0],
  [[[40, 192], [360, 189], [690, 187]], 0],
]

function ellipse(cx, cy, rx, ry) {
  const points = []
  for (let i = 0; i <= 26; i++) {
    const a = -Math.PI / 2 - (i / 24) * Math.PI * 2
    points.push([cx + rx * Math.cos(a), cy + ry * Math.sin(a)])
  }
  return points
}

function sine(x0, x1, y, amp) {
  const points = []
  for (let x = x0; x <= x1; x += 10) points.push([x, y - amp * Math.sin(((x - x0) / (x1 - x0)) * Math.PI * 4)])
  return points
}

// A Catmull-Rom curve through the points, one point every 3 units.
function smooth(points) {
  if (points.length < 3) {
    const [a, b] = [points[0], points.at(-1)]
    const n = Math.max(1, Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / 3))
    return Array.from({length: n + 1}, (_, i) => [a[0] + ((b[0] - a[0]) * i) / n, a[1] + ((b[1] - a[1]) * i) / n])
  }
  const out = []
  for (let i = 0; i < points.length - 1; i++) {
    const p0 = points[Math.max(0, i - 1)]
    const p1 = points[i]
    const p2 = points[i + 1]
    const p3 = points[Math.min(points.length - 1, i + 2)]
    const n = Math.max(1, Math.ceil(Math.hypot(p2[0] - p1[0], p2[1] - p1[1]) / 3))
    for (let j = 0; j < n; j++) {
      const t = j / n
      const t2 = t * t
      const t3 = t2 * t
      const at = c =>
        0.5 * (2 * p1[c] + (-p0[c] + p2[c]) * t + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t2 + (-p0[c] + 3 * p1[c] - 3 * p2[c] + p3[c]) * t3)
      out.push([at(0), at(1)])
    }
  }
  out.push(points.at(-1))
  return out
}

// The sample line as strokes: each point keeps the time it is written, at
// 420 units a second, with a pause between strokes.
function sample() {
  let clock = 0.3
  return LINE.map(([stroke, tag]) => {
    const points = smooth(stroke)
    let last = points[0]
    const timed = points.map(p => {
      clock += Math.hypot(p[0] - last[0], p[1] - last[1]) / 420
      last = p
      return {x: p[0], y: p[1], born: clock}
    })
    clock += 0.12
    timed.tag = tag
    return timed
  })
}

const FLOATS = 16

// The ribbon of each stroke: two vertices at each point, and a half disc at
// each end, as in the pen. A vertex keeps its center, the stroke's normal
// there, and its direction out of the center.
function ribbons(strokes, color, width, start) {
  const data = []
  const indices = []
  const vertex = (p, normal, dx, dy, side, along, total, seed) => {
    data.push(p.x, p.y, normal[0], normal[1], dx, dy, side, width, along, total, seed, start + p.born, ...color)
    return data.length / FLOATS - 1
  }
  strokes.forEach((points, seed) => {
    if (points.length === 0) return
    const along = [0]
    for (let i = 1; i < points.length; i++)
      along.push(along[i - 1] + Math.hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y))
    const total = along.at(-1)
    const dirs = points.map((p, i) => {
      const a = points[Math.max(0, i - 1)]
      const b = points[Math.min(points.length - 1, i + 1)]
      const dx = b.x - a.x
      const dy = b.y - a.y
      const l = Math.hypot(dx, dy) || 1
      return [dx / l, dy / l]
    })
    let before = null
    points.forEach((p, i) => {
      const [tx, ty] = dirs[i]
      const normal = [-ty, tx]
      const left = vertex(p, normal, -ty, tx, -1, along[i], total, seed)
      const right = vertex(p, normal, ty, -tx, 1, along[i], total, seed)
      if (before) indices.push(before[0], before[1], left, before[1], right, left)
      before = [left, right]
    })
    const cap = (i, sign) => {
      const p = points[i]
      const [tx, ty] = dirs[i]
      const normal = [-ty, tx]
      const center = vertex(p, normal, 0, 0, 0, along[i], total, seed)
      let last = null
      for (let s = 0; s <= 8; s++) {
        const a = Math.PI / 2 - (s / 8) * Math.PI
        const dx = sign * (tx * Math.cos(a) - ty * Math.sin(a))
        const dy = sign * (ty * Math.cos(a) + tx * Math.sin(a))
        const rim = vertex(p, normal, dx, dy, 1, along[i], total, seed)
        if (last !== null) indices.push(center, last, rim)
        last = rim
      }
    }
    cap(0, -1)
    cap(points.length - 1, 1)
  })
  return {data: new Float32Array(data), indices: new Uint32Array(indices)}
}

// The written points and the strokes, as float textures 1024 wide.
function table(rows) {
  const width = Math.max(1, Math.min(1024, rows.length))
  const height = Math.max(1, Math.ceil(rows.length / 1024))
  const data = new Float32Array(width * height * 4)
  rows.forEach((row, i) => data.set(row, i * 4))
  return {width, height, data}
}

const ATTRIBUTES = [
  ["a_center", 2, 0],
  ["a_normal", 2, 2],
  ["a_dir", 2, 4],
  ["a_side", 1, 6],
  ["a_width", 1, 7],
  ["a_along", 1, 8],
  ["a_total", 1, 9],
  ["a_seed", 1, 10],
  ["a_born", 1, 11],
  ["a_color", 4, 12],
]

function compile(gl, kind, source) {
  const shader = gl.createShader(kind)
  gl.shaderSource(shader, source)
  gl.compileShader(shader)
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader))
  return shader
}

// Every ribbon program reads its attributes at the same places, so one
// vertex array serves them all.
function link(gl, vertex, fragment) {
  const p = gl.createProgram()
  gl.attachShader(p, compile(gl, gl.VERTEX_SHADER, vertex))
  gl.attachShader(p, compile(gl, gl.FRAGMENT_SHADER, fragment))
  ATTRIBUTES.forEach(([name], i) => gl.bindAttribLocation(p, i, name))
  gl.linkProgram(p)
  if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p))
  return p
}

const programOf = (gl, pass) =>
  pass.kind === "ribbon"
    ? link(gl, ribbonVertex(pass.vertex), ribbonFragment(pass.fragment))
    : pass.kind === "particles"
      ? link(gl, particlesVertex(pass.vertex), particlesFragment(pass.fragment))
      : link(gl, screenVertex, screenFragment(pass.fragment))


function texture(gl) {
  const t = gl.createTexture()
  gl.bindTexture(gl.TEXTURE_2D, t)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE)
  return t
}

const sourceOf = effect =>
  effect.passes
    .map(pass => {
      const head = `// ${pass.kind} pass${pass.grow ? `, grown by ${pass.grow} px` : ""}${pass.count ? `, ${pass.count} particles` : ""}${pass.blend ? `, ${pass.blend} blend` : ""}`
      const hooks = [pass.vertex, pass.fragment].filter(Boolean).map(s => s.trim())
      return [head, ...(hooks.length ? hooks : ["// the default hooks: the ink as it is"])].join("\n")
    })
    .join("\n\n")

function card(root, effect, cards) {
  const figure = document.createElement("figure")
  figure.className = "shader"
  figure.innerHTML = `
    <canvas class="shader__canvas" aria-label="${effect.name}"></canvas>
    <figcaption class="shader__caption">
      <b>${effect.name}</b> <span>${effect.note}</span>
      <button type="button" class="shader__again">Start again</button>
      <button type="button" class="shader__clear">Clear my strokes</button>
    </figcaption>
    <details class="shader__source"><summary>Shaders</summary><pre></pre></details>`
  figure.querySelector("pre").textContent = sourceOf(effect)
  root.append(figure)
  const canvas = figure.querySelector("canvas")
  const said = figure.querySelector(".shader__caption span")
  const gl = canvas.getContext("webgl2", {antialias: false, premultipliedAlpha: true, alpha: true})
  if (!gl) {
    said.textContent = "This browser has no WebGL2."
    return
  }
  let passes
  try {
    passes = effect.passes.map(pass => ({...pass, program: programOf(gl, pass), at: new Map()}))
  } catch (error) {
    said.textContent = String(error)
    console.error(effect.name, error)
    return
  }
  const vao = gl.createVertexArray()
  const vbo = gl.createBuffer()
  const ibo = gl.createBuffer()
  gl.bindVertexArray(vao)
  gl.bindBuffer(gl.ARRAY_BUFFER, vbo)
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ibo)
  ATTRIBUTES.forEach(([, size, offset], at) => {
    gl.enableVertexAttribArray(at)
    gl.vertexAttribPointer(at, size, gl.FLOAT, false, FLOATS * 4, offset * 4)
  })
  const empty = gl.createVertexArray()
  const points = texture(gl)
  const strokes = texture(gl)
  const below = texture(gl)
  gl.bindTexture(gl.TEXTURE_2D, below)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR)
  const multi = gl.createFramebuffer()
  const multiColor = gl.createRenderbuffer()
  const multiDepth = gl.createRenderbuffer()
  const copy = gl.createFramebuffer()
  let made = [0, 0]

  const now = () => performance.now() / 1000
  const state = {start: now(), strokes: sample(), mine: [], count: 0, pointCount: 0, strokeCount: 0, visible: false, pointer: [0, 0, 0]}
  const all = () => [...state.strokes, ...state.mine]
  const sends = () => {
    const strokesNow = all()
    const {data, indices} = ribbons(strokesNow, effect.ink, 2.2, state.start)
    gl.bindVertexArray(vao)
    gl.bindBuffer(gl.ARRAY_BUFFER, vbo)
    gl.bufferData(gl.ARRAY_BUFFER, data, gl.DYNAMIC_DRAW)
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ibo)
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, indices, gl.DYNAMIC_DRAW)
    state.count = indices.length
    // In the order they were written, for the search by time.
    const pointRows = strokesNow.flatMap((s, seed) => s.map(p => [p.x, p.y, state.start + p.born, seed])).sort((a, b) => a[2] - b[2])
    const strokeRows = strokesNow.map(s => {
      let total = 0
      for (let i = 1; i < s.length; i++) total += Math.hypot(s[i].x - s[i - 1].x, s[i].y - s[i - 1].y)
      return [total, state.start + (s[0]?.born ?? 0), state.start + (s.at(-1)?.born ?? 0), s.tag ?? 1]
    })
    for (const [t, rows] of [[points, pointRows], [strokes, strokeRows]]) {
      const {width, height, data} = table(rows)
      gl.bindTexture(gl.TEXTURE_2D, t)
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA32F, width, height, 0, gl.RGBA, gl.FLOAT, data)
    }
    state.pointCount = pointRows.length
    state.strokeCount = strokeRows.length
  }
  sends()

  // A stroke written here is born at its own time, so a replay writes it
  // again as it was written.
  const scale = () => canvas.clientWidth / WIDTH
  const toCard = event => {
    const box = canvas.getBoundingClientRect()
    return {x: (event.clientX - box.left) / scale(), y: (event.clientY - box.top) / scale(), born: now() - state.start}
  }
  let writing = null
  canvas.addEventListener("pointerdown", event => {
    canvas.setPointerCapture(event.pointerId)
    writing = [toCard(event)]
    writing.tag = 1
    state.mine.push(writing)
    sends()
  })
  canvas.addEventListener("pointermove", event => {
    const at = toCard(event)
    state.pointer = [at.x, at.y, 1]
    if (!writing) return
    for (const one of event.getCoalescedEvents?.() ?? [event]) writing.push(toCard(one))
    sends()
  })
  canvas.addEventListener("pointerleave", () => (state.pointer = [0, 0, 0]))
  const lifts = () => (writing = null)
  canvas.addEventListener("pointerup", lifts)
  canvas.addEventListener("pointercancel", lifts)
  const restarts = () => {
    state.start = now()
    sends()
  }
  figure.querySelector(".shader__again").addEventListener("click", restarts)
  figure.querySelector(".shader__clear").addEventListener("click", () => {
    state.mine = []
    sends()
  })

  const uniform = (pass, name) => {
    if (!pass.at.has(name)) pass.at.set(name, gl.getUniformLocation(pass.program, name))
    return pass.at.get(name)
  }

  // Every pass draws into a framebuffer with 4 samples to a pixel. A screen
  // pass first copies it to a texture, then draws over all of it. The last
  // step copies the framebuffer to the canvas.
  const draws = () => {
    const ratio = window.devicePixelRatio || 1
    const w = Math.round(canvas.clientWidth * ratio)
    const h = Math.round(canvas.clientHeight * ratio)
    if (canvas.width !== w || canvas.height !== h) {
      canvas.width = w
      canvas.height = h
    }
    if (made[0] !== w || made[1] !== h) {
      gl.bindRenderbuffer(gl.RENDERBUFFER, multiColor)
      gl.renderbufferStorageMultisample(gl.RENDERBUFFER, Math.min(4, gl.getParameter(gl.MAX_SAMPLES)), gl.RGBA8, w, h)
      gl.bindFramebuffer(gl.FRAMEBUFFER, multi)
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.RENDERBUFFER, multiColor)
      gl.bindRenderbuffer(gl.RENDERBUFFER, multiDepth)
      gl.renderbufferStorageMultisample(gl.RENDERBUFFER, Math.min(4, gl.getParameter(gl.MAX_SAMPLES)), gl.DEPTH_COMPONENT24, w, h)
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, multiDepth)
      gl.bindTexture(gl.TEXTURE_2D, below)
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null)
      gl.bindFramebuffer(gl.FRAMEBUFFER, copy)
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, below, 0)
      made = [w, h]
    }
    const t = now()
    const age = t - state.start
    if (effect.loop && age > effect.loop) restarts()
    if (effect.replay && !writing && age > Math.max(...all().flat().map(p => p.born)) + 2.5) restarts()
    gl.bindFramebuffer(gl.FRAMEBUFFER, multi)
    gl.viewport(0, 0, w, h)
    gl.clearColor(0, 0, 0, 0)
    gl.clear(gl.COLOR_BUFFER_BIT)
    passes.forEach(pass => {
      if (pass.kind === "screen") {
        gl.bindFramebuffer(gl.READ_FRAMEBUFFER, multi)
        gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, copy)
        gl.blitFramebuffer(0, 0, w, h, 0, 0, w, h, gl.COLOR_BUFFER_BIT, gl.NEAREST)
        gl.bindFramebuffer(gl.FRAMEBUFFER, multi)
      }
      gl.useProgram(pass.program)
      gl.uniform1f(uniform(pass, "u_time"), t)
      gl.uniform1f(uniform(pass, "u_start"), state.start)
      gl.uniform2f(uniform(pass, "u_size"), w, h)
      gl.uniform1f(uniform(pass, "u_k"), ratio * scale())
      gl.uniform1f(uniform(pass, "u_grow"), pass.grow ?? 0)
      gl.uniform3f(uniform(pass, "u_pointer"), ...state.pointer)
      gl.uniform1i(uniform(pass, "u_pointCount"), state.pointCount)
      gl.uniform1i(uniform(pass, "u_strokeCount"), state.strokeCount)
      ;[[points, "u_points"], [strokes, "u_strokes"], [below, "u_below"]].forEach(([tex, name], unit) => {
        gl.activeTexture(gl.TEXTURE0 + unit)
        gl.bindTexture(gl.TEXTURE_2D, tex)
        gl.uniform1i(uniform(pass, name), unit)
      })
      if (pass.kind === "screen") gl.disable(gl.BLEND)
      else {
        gl.enable(gl.BLEND)
        if (pass.blend === "add") gl.blendFunc(gl.ONE, gl.ONE)
        else gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA)
      }
      if (pass.kind === "ribbon") {
        gl.clear(gl.DEPTH_BUFFER_BIT)
        gl.enable(gl.DEPTH_TEST)
        gl.depthFunc(gl.LESS)
        gl.bindVertexArray(vao)
        gl.drawElements(gl.TRIANGLES, state.count, gl.UNSIGNED_INT, 0)
        gl.disable(gl.DEPTH_TEST)
      } else if (pass.kind === "particles") {
        gl.bindVertexArray(empty)
        gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, pass.count)
      } else {
        gl.bindVertexArray(empty)
        gl.drawArrays(gl.TRIANGLES, 0, 3)
      }
    })
    gl.bindFramebuffer(gl.READ_FRAMEBUFFER, multi)
    gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, null)
    gl.blitFramebuffer(0, 0, w, h, 0, 0, w, h, gl.COLOR_BUFFER_BIT, gl.NEAREST)
  }
  cards.push({figure, state, draws})
}

function mount(root) {
  const cards = []
  EFFECTS.forEach(effect => card(root, effect, cards))
  const seen = new IntersectionObserver(entries =>
    entries.forEach(entry => {
      const one = cards.find(c => c.figure === entry.target)
      if (one) one.state.visible = entry.isIntersecting
    }),
  )
  cards.forEach(c => seen.observe(c.figure))
  const frame = () => {
    cards.forEach(c => c.state.visible && c.draws())
    requestAnimationFrame(frame)
  }
  requestAnimationFrame(frame)
}

document.querySelectorAll(".shaders").forEach(mount)
