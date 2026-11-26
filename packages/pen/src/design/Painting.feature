Feature: Painting

  The GPU draws the ink. Each finished stroke is a ribbon of triangles, built
  once in one buffer, and each frame draws the whole buffer into one canvas
  the size of the view. The ribbon follows the line at half the width on each
  side, with a round cap at each end and a round outer side at each sharp
  turn. A curve is cut into straight pieces until each piece is within 0.02
  pad units of the curve. A ribbon covers a point when one of its triangles
  holds it.

  The newest stroke is nearest. A new stroke on top adds its own triangles,
  and any other change of the strokes builds the buffer again. Strokes that
  move are drawn after the others, at the finger's offset. A paint area
  covers its inside, less its cuts.

  For the shader effects, each vertex keeps where it lies on its stroke:
  how far along the stroke, in pad units, the stroke's number, and the time
  the pen wrote it, in seconds. Only a stroke the pen writes on this page
  keeps its times: a stroke from before has none. The host gives four
  numbers of its own to the pad, and every shader of an effect reads them
  as `u_host`. They are 0 until the host sets them.

  On a backdrop with the glaze, the painter first draws the ink alone over
  a clear ground, with the normal blend, so an opaque stroke covers the
  strokes under it. Then it lays the whole ink once over the page: it
  multiplies a light page and screens a dark one. Without the glaze, or
  without a backdrop, the painter draws the ink straight on the canvas.

  The host can ask a picture of a rectangle of the pad. The painter draws
  the paper, the backdrop and the ink again for that rectangle, at the
  scale the host gives: so many pixels for each pad unit.

  The view is at the top left corner with zoom 1, so screen points and pad
  points are the same.

  Background:
    Given a blank pad
    And I set the width to 10

  Scenario: A dot is a disc
    When the pen taps (100,100)
    Then the ribbon covers (104,100)
    And the ribbon does not cover (104,104)

  Scenario: A wide dot is round
    Given I set the width to 768
    When the pen taps (500,500)
    Then the ribbon covers (879.7,550)
    And the ribbon does not cover (881.7,550.3)

  Scenario: A line keeps its width
    When the pen draws through "100,100 200,100"
    Then the ribbon covers (150,104.8)
    And the ribbon does not cover (150,105.2)

  Scenario: With the pressure, a line is narrower where the pen pressed lightly
    Given I turn the pressure on
    When the pen draws through (100,100) at pressure 0.05 and (200,100) at pressure 0.1
    Then the ribbon covers (195,104.5)
    And the ribbon does not cover (105,104)

  Scenario: A new normal pressure redraws the lines drawn with the pressure
    Given I turn the pressure on
    When the pen draws through (100,100) at pressure 0.04 and (200,100) at pressure 0.08
    And I set the normal pressure to 0.04
    Then the ribbon covers (105,104.5)

  Scenario: Without the pressure, a light touch keeps the width
    When the pen draws through (100,100) at pressure 0.5 and (200,100) at pressure 1
    Then the ribbon covers (105,104.8)

  Scenario: With the pressure, the live stroke is narrower where the pen pressed lightly
    Given I turn the pressure on
    When the pen goes down at (100,100) at pressure 0.05 and moves to (200,100) at pressure 0.1
    Then the live ribbon covers (195,104.5)
    And the live ribbon does not cover (105,104)

  Scenario: A line has a round cap at each end
    When the pen draws through "100,100 200,100"
    Then the ribbon covers (204,100)
    And the ribbon does not cover (204,104)

  Scenario: A sharp turn is round on its outer side
    When the pen draws through "100,100 200,100 200,200"
    Then the ribbon covers (203,97)
    And the ribbon does not cover (204,96)

  Scenario: A curve's ribbon stays within 0.02 of the curve
    When the pen draws a circle of radius 100 around (300,300)
    Then the middle of the ribbon is within 0.02 of the stroke's curves

  Scenario: The newest stroke is nearest
    Given the pen drew a stroke "a" through "100,100 200,100"
    When the pen draws a stroke "b" through "150,50 150,150"
    Then the stroke "b" is nearer than the stroke "a"

  Scenario: A new stroke adds only its own triangles
    Given the pen drew a stroke "a" through "100,100 200,100"
    When the pen draws a stroke "b" through "100,200 200,200"
    Then the buffer was not built again

  Scenario: A delete builds the buffer again
    Given the pen drew a stroke "a" through "100,100 200,100"
    And the pen drew a stroke "b" through "100,200 200,200"
    And one finger circled through "50,150 250,150 250,250 50,250 50,160"
    When I delete the selection
    Then the buffer was built again with 1 stroke

  Scenario: Strokes that move are drawn after the others
    Given the pen drew a stroke "a" through "100,100 200,100"
    And the pen drew a stroke "b" through "100,300 200,300"
    And the pen drew a stroke "c" through "100,500 200,500"
    And one finger circled through "50,250 250,250 250,350 50,350 50,260"
    When one finger drags from (150,300) to (150,350) and stays down
    Then the frame draws "a c", then "b" moved by (0,50)

  Scenario: A vertex knows how far along its stroke it lies
    When the pen draws through "100,100 200,100"
    Then the vertices at (100,100) lie 0 along their stroke
    And the vertices at (200,100) lie 100 along their stroke

  Scenario: A vertex knows its stroke's number
    Given the pen drew a stroke "a" through "100,100 200,100"
    When the pen draws a stroke "b" through "100,200 200,200"
    Then the vertices of the stroke "b" have the number 1

  Scenario: A vertex keeps the time the pen wrote it
    When the pen writes through "100,100 200,100" from 2 s to 3 s
    Then the vertices at (100,100) were written at 2 s
    And the vertices at (200,100) were written at 3 s

  Scenario: A stroke from before the page keeps no time
    When the pad loads a stroke through "100,100 200,100" written at 2 s
    Then the vertices at (100,100) were written long ago

  Scenario: The host's numbers are 0 at first
    Then the host's numbers are "0 0 0 0"

  Scenario: The pad keeps the numbers the host gives
    When the host gives the numbers "120 3.5 1 0"
    Then the host's numbers are "120 3.5 1 0"

  Scenario: Every shader of an effect reads the host's numbers
    Then every shader of a ribbon, particles and screen pass declares "uniform vec4 u_host;"

  Scenario: A stroke with no ink takes the theme's text color
    Given the theme is dark
    When the pen draws through "100,100 200,100"
    Then the ribbon has the dark theme's text color

  Scenario: A watercolor stroke keeps its brush's opacity
    When the host loads a watercolor stroke through "100,100 200,100"
    Then the ribbon's opacity is 0.45

  Scenario: The live stroke has a ribbon before the lift
    When the pen goes down at (100,100) and moves to (200,100)
    Then the live ribbon covers (150,100)

  Scenario: A paint area covers its inside
    When the paint tool draws through "100,100 300,100 300,300 100,300 100,100"
    Then the ribbon covers (200,200)

  Scenario: A cut removes the ink of a paint area
    Given the paint tool drew through "100,100 300,100 300,300 100,300 100,100"
    When the eraser goes from (150,200) to (250,200)
    Then the ribbon does not cover (200,200)
    And the ribbon covers (200,250)

  Scenario: A snapshot frames its rectangle
    Given a painter that keeps its snapshots
    When the host asks a snapshot of 300 by 200 at (100,50) with scale 2
    Then the painter draws from (100,50) with 2 pixels for each unit
    And the painter draws 600 by 400 pixels

  Scenario: A snapshot's size rounds up to whole pixels
    Given a painter that keeps its snapshots
    When the host asks a snapshot of 100.2 by 50 at (0,0) with scale 1.5
    Then the painter draws 151 by 75 pixels

  Scenario: A snapshot of an empty rectangle is nothing
    Given a painter that keeps its snapshots
    When the host asks a snapshot of 0 by 200 at (100,50) with scale 2
    Then the host gets no picture

  Scenario: A pad with no painter gives no snapshot
    When the host asks a snapshot of 300 by 200 at (100,50) with scale 2
    Then the host gets no picture

  Scenario: On a light backdrop, the glaze lays the ink once to multiply the page
    Given the host lays a backdrop
    When the host turns the glaze on
    Then the ink is laid once and multiplies the page

  Scenario: On a dark backdrop, the glaze lays the ink once to screen the page
    Given the host lays a backdrop
    And the theme is dark
    When the host turns the glaze on
    Then the ink is laid once and screens the page

  Scenario: Without the glaze, the ink is drawn straight over the backdrop
    When the host lays a backdrop
    Then the ink is drawn straight on the canvas

  Scenario: Without a backdrop, the glaze leaves the ink straight on the canvas
    When the host turns the glaze on
    Then the ink is drawn straight on the canvas
