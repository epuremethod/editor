// The palettes of Compass. All colors holds five hues at full strength and
// tone 0.5: red 27°, magenta 330°, blue 255°, green 150° and yellow 95°.
// Steps, N, holds the same kind of colors, 72° apart from the same red, and
// moves by notches. All colors and Steps show their letters, P and N. Teacher holds
// the text color of the theme, #009e77, #9078e8, #ff7438 and #0e7896, the
// colors of docs/assets/teacher.js, in the light theme then in the dark.
export const PALETTES = [
  {name: "All colors", symbol: "P", colors: [{l: 0.6491, c: 0.2367, h: 27}, {l: 0.6652, c: 0.3033, h: 330}, {l: 0.6065, c: 0.1998, h: 255}, {l: 0.8817, c: 0.2226, h: 150}, {l: 0.8863, c: 0.1801, h: 95}]},
  {name: "Steps", symbol: "N", notches: true, colors: [{l: 0.6491, c: 0.2367, h: 27}, {l: 0.6201, c: 0.3053, h: 315}, {l: 0.6895, c: 0.1668, h: 243}, {l: 0.8893, c: 0.1742, h: 171}, {l: 0.9009, c: 0.1867, h: 99}]},
  {name: "Teacher", symbol: "cap", colors: [{l: 0.1822, c: 0, h: 0}, {l: 0.6208, c: 0.1263, h: 167.59}, {l: 0.6457, c: 0.1628, h: 290.99}, {l: 0.7169, c: 0.1844, h: 41.89}, {l: 0.533, c: 0.0969, h: 223.99}], dark: [{l: 0.931, c: 0, h: 0}, {l: 0.6208, c: 0.1263, h: 167.59}, {l: 0.6457, c: 0.1628, h: 290.99}, {l: 0.7169, c: 0.1844, h: 41.89}, {l: 0.533, c: 0.0969, h: 223.99}]},
]
