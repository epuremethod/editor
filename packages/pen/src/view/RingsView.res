// A ring of color as SVG, in screen pixels: the ring of a well draws its
// ring with it.

let number = Ink.number

let hexPoints = (c: Rings.spot, r, ~angle=0.) =>
  Array.fromInitializer(~length=6, index => {
    let a = angle +. Int.toFloat(index) *. Rings.pi /. 3.
    `${number(c.x +. Math.cos(a) *. r)},${number(c.y +. Math.sin(a) *. r)}`
  })->Array.join(" ")

// A ring, kept from drawing again while the pen only moves.

module RingSlices = {
  @react.component
  let make = (~ring: Rings.ring, ~gaps: bool, ~peek: option<float>, ~memoKey as _: string) => {
    let base = Math.atan2(~y=ring.dir.y, ~x=ring.dir.x)
    let reach = peek->Option.getOr(ring.reach)
    let per = 2. *. Rings.pi /. Rings.turns
    let mid = Rings.apexBack +. Rings.depth /. 2.
    let paint = f => {
      let c = Rings.around(ring.base, ring.param, ring.sense *. f)
      gaps && ring.param != Rings.C && !Color.inRange(c) ? "#2b2b2b" : Color.css(c)
    }
    let slices = Math.ceil(48. *. reach)->Float.toInt
    let outer = Rings.apexBack +. Rings.depth
    let inner = Rings.apexBack
    let at = (r, t) => `${number(ring.apex.x +. Math.cos(t) *. r)} ${number(ring.apex.y +. Math.sin(t) *. r)}`
    let a = base -. reach -. 0.12
    <g>
      {Array.fromInitializer(~length=slices, index => {
        let a0 = -.reach +. 2. *. reach *. Int.toFloat(index) /. Int.toFloat(slices)
        let a1 = -.reach +. 2. *. reach *. Int.toFloat(index + 1) /. Int.toFloat(slices)
        <path
          key={index->Int.toString}
          d={`M${at(outer, base +. a0)}A${number(outer)} ${number(outer)} 0 0 1 ${at(outer, base +. a1 +. 0.01)}L${at(inner, base +. a1 +. 0.01)}A${number(inner)} ${number(inner)} 0 0 0 ${at(inner, base +. a0)}Z`}
          fill={paint((a0 +. a1) /. 2. /. per)}
        />
      })->React.array}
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
    </g>
  }
  let make = React.memoCustomCompareProps(make, (a, b) => a.memoKey == b.memoKey)
}
