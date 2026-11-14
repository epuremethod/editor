// A printed page cut in four tiles, to try the backdrop in the playground:
// `?backdrop`. Each tile is 512 pixels for 256 pad units, as a PDF drawn at
// twice the zoom.

let tile: (int, int) => Backdrop.image = %raw(`(column, row) => {
  const canvas = document.createElement("canvas")
  canvas.width = canvas.height = 512
  const context = canvas.getContext("2d")
  context.fillStyle = "#fffdf6"
  context.fillRect(0, 0, 512, 512)
  context.translate(-column * 512, -row * 512)
  context.scale(2, 2)
  context.fillStyle = "#111"
  context.font = "bold 22px Georgia, serif"
  context.fillText("Open sets", 40, 60)
  context.font = "15px Georgia, serif"
  const lines = [
    "Definition. A subset U of a metric space X is open",
    "when every point of U is the center of a ball",
    "that lies inside U.",
    "",
    "Theorem. A union of open sets is open, and a finite",
    "intersection of open sets is open.",
    "",
    "Proof. Let x lie in the union. Then x lies in one",
    "of the sets, and a ball around x lies inside it.",
  ]
  lines.forEach((line, index) => context.fillText(line, 40, 110 + index * 24))
  context.fillRect(40, 340, 220, 60)
  context.strokeStyle = "#111"
  context.lineWidth = 1
  context.beginPath()
  context.arc(380, 380, 70, 0, Math.PI * 2)
  context.stroke()
  return canvas
}`)

let backdrop = (): Backdrop.t => {
  let tiles = [(0, 0), (1, 0), (0, 1), (1, 1)]->Array.map(((column, row)): Backdrop.tile => {
    key: `page-1/${Int.toString(column)}-${Int.toString(row)}`,
    image: tile(column, row),
    x: Int.toFloat(column) *. 256.,
    y: Int.toFloat(row) *. 256.,
    width: 256.,
    height: 256.,
  })
  {paper: "#e9e6dd", tiles, kept: []}
}
