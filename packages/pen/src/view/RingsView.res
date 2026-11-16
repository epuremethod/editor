// A ring of color as SVG, in screen pixels: the ring of a well draws its
// rings with it.

let number = Ink.number

let hexPoints = (c: Rings.spot, r, ~angle=0.) =>
  Array.fromInitializer(~length=6, index => {
    let a = angle +. Int.toFloat(index) *. Rings.pi /. 3.
    `${number(c.x +. Math.cos(a) *. r)},${number(c.y +. Math.sin(a) *. r)}`
  })->Array.join(" ")

let hexagon = (key, c, r, fill, ~ring=?, ~angle=0., ~opacity=1.) =>
  <polygon
    key
    points={hexPoints(c, r, ~angle)}
    fill
    fillOpacity={Float.toString(opacity)}
    stroke=?ring
    strokeWidth={ring == None ? "0" : "2"}
  />

// A ring, kept from drawing again while the pen only moves.

module RingSlices = {
  @react.component
  let make = (~ring: Rings.ring, ~form: string, ~gaps: bool, ~peek: option<float>, ~memoKey as _: string) => {
    let base = Math.atan2(~y=ring.dir.y, ~x=ring.dir.x)
    let reach = peek->Option.getOr(ring.reach)
    let per = 2. *. Rings.pi /. Rings.turns
    let mid = Rings.apexBack +. Rings.depth /. 2.
    let paint = (f, steps) => {
      let c = Rings.around(ring.base, ring.param, f, steps)
      gaps && ring.param != Rings.C && !Color.inRange(c) ? "#2b2b2b" : Color.css(c)
    }
    let label = {
      let a = base -. reach -. 0.12
      <text
        x={number(ring.apex.x +. Math.cos(a) *. mid)}
        y={number(ring.apex.y +. Math.sin(a) *. mid +. 4.)}
        textAnchor="middle"
        fontSize="12px"
        fontFamily="ui-monospace, monospace"
        fill="#6b6b6b"
      >
        {React.string(Rings.paramName(ring.param))}
      </text>
    }
    if form == "hexagons" {
      let step = per /. Int.toFloat(Rings.ringSteps)
      let size = Math.min(Rings.depth /. 2. -. 4., mid *. step /. 2. -. 1.)
      let far = Math.floor(reach /. step +. 1e-9)->Float.toInt
      let near = Math.abs(Int.toFloat(far) *. step -. Rings.pi) < 1e-6 ? far - 1 : far
      <g>
        {Array.fromInitializer(~length=far + near + 1, index => {
          let k = index - near
          let a = base +. Int.toFloat(k) *. step
          hexagon(
            k->Int.toString,
            ({x: ring.apex.x +. Math.cos(a) *. mid, y: ring.apex.y +. Math.sin(a) *. mid}: Rings.spot),
            size,
            paint(Int.toFloat(k) /. Int.toFloat(Rings.ringSteps), Rings.ringSteps),
            ~angle=a,
          )
        })->React.array}
        label
      </g>
    } else {
      let slices = Math.ceil(48. *. reach)->Float.toInt
      <g>
        {Array.fromInitializer(~length=slices, index => {
          let a0 = -.reach +. 2. *. reach *. Int.toFloat(index) /. Int.toFloat(slices)
          let a1 = -.reach +. 2. *. reach *. Int.toFloat(index + 1) /. Int.toFloat(slices)
          let at = (r, t) => `${number(ring.apex.x +. Math.cos(t) *. r)} ${number(ring.apex.y +. Math.sin(t) *. r)}`
          let outer = Rings.apexBack +. Rings.depth
          let inner = Rings.apexBack
          <path
            key={index->Int.toString}
            d={`M${at(outer, base +. a0)}A${number(outer)} ${number(outer)} 0 0 1 ${at(outer, base +. a1 +. 0.01)}L${at(inner, base +. a1 +. 0.01)}A${number(inner)} ${number(inner)} 0 0 0 ${at(inner, base +. a0)}Z`}
            fill={paint((a0 +. a1) /. 2. /. per, 0)}
          />
        })->React.array}
        label
      </g>
    }
  }
  let make = React.memoCustomCompareProps(make, (a, b) => a.memoKey == b.memoKey)
}
