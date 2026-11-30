open EpureVitest

// The GLSL of the curves repeats the math of Curve.res: it must hold the
// same constants.

test("The shaders cut a curve with the constants of Curve.res", () => {
  expect(Curve.most).toBe(16)
  expect(Curve.tolerance).toBe(0.25)
  [Curve.glsl, Effect.ribbonVertex(None), Painter.lineVertex]->Array.forEach(source => {
    expect(source->String.includes("const int MOST = 16;")).toBe(true)
    expect(source->String.includes("const float TOLERANCE = 0.25;")).toBe(true)
    expect(source->String.includes(`const int SIDES = ${Curve.sides->Int.toString};`)).toBe(true)
  })
})
