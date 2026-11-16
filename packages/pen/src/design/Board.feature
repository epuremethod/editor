Feature: Board

  The Board is the fourth palette of the Picker cell. Its sign is a
  painter's palette. While the picker is the Board, a board of paint shows
  above the wells of the tray, as wide as a row of wells. It moves, hides and
  stays in the window with the tray. Under another palette the board hides,
  and it keeps its paint.

  The pen lays its color on an empty place of the board. A stroke that
  starts on paint takes that paint. Along its way, the brush takes some of
  the paint under it and lays some of its own, so a stroke from one paint
  through another mixes them. A tap on paint takes its color for the pen,
  and the lift of a stroke takes the color under the pen. The eraser removes
  paint. A finger on the board drags the tray. A hold of the pen on a well
  opens its ring, as under Ring. The host saves the paint with the tray, so
  a reload keeps it.

  The scenarios place a point of the board from its top left corner, in
  pixels. The board is 288 by 144 px.

  Background:
    Given a blank pad with a board of paint

  # The Board in the Picker cell

  Scenario: Choosing the Board shows the board
    Given the picker shows the Ring
    And the pen tapped the tool "picker"
    When the pen taps the palette "palette"
    Then the board shows

  Scenario: Another palette hides the board
    When the pen chooses the palette "ring"
    Then the board is hidden

  Scenario: The board keeps its paint under another palette
    Given the pen laid the "red" well at (60,60) on the board
    And the pen chose the palette "ring"
    When the pen chooses the palette "palette"
    Then the board holds the color of the "red" well at (60,60)

  # The board goes with the tray

  Scenario: The board sits above the wells, as wide as a row
    Then the board is 288 by 144 px, above the wells

  Scenario: The board stays in the window
    Given the tray is at (700,300) in a window of 1024 by 768
    When a finger drags from the "red" well by (0,-300)
    Then the tray is at (700,144)

  Scenario: A finger drags the tray from the board
    Given the tray is at (700,300) in a window of 1024 by 768
    When a finger drags from the board by (-200,100)
    Then the tray is at (500,400)

  Scenario: A finger tap on the page hides the board
    When one finger taps the page
    Then the board is hidden

  # The pen paints

  Scenario: A tap of the pen lays its color on an empty place
    Given the pen tapped the "red" well
    When the pen taps the board at (60,60)
    Then the board holds the color of the "red" well at (60,60)

  Scenario: A stroke from one paint through another mixes them
    Given the pen laid the "red" well at (60,72) on the board
    And the pen laid the "blue" well at (140,72) on the board
    When the pen strokes the board from (60,72) to (140,72)
    Then the board at (140,72) holds a mix of the "red" and the "blue" wells

  Scenario: A tap on paint takes its color
    Given the pen laid the "red" well at (60,60) on the board
    And the pen tapped the "blue" well
    When the pen taps the board at (60,60)
    Then the pen has the color of the "red" well

  Scenario: The lift of a stroke takes the color under the pen
    Given the pen laid the "red" well at (60,72) on the board
    And the pen laid the "blue" well at (140,72) on the board
    When the pen strokes the board from (60,72) to (140,72)
    Then the pen has the color that the board holds at (140,72)

  Scenario: The eraser removes paint
    Given the pen laid the "red" well at (60,60) on the board
    And the pen tapped the tool "eraser"
    When the pen strokes the board from (40,60) to (80,60)
    Then the board is empty at (60,60)

  Scenario: A stroke on the board leaves the page blank
    When the pen strokes the board from (40,60) to (120,60)
    Then the page is blank

  # The wells under the Board

  Scenario: A hold on a well opens its ring of hues
    When the pen holds the "red" well
    Then the ring of hues of the "red" well is open

  # What a reload keeps

  Scenario: A reload keeps the paint
    Given the pen laid the "red" well at (60,60) on the board
    When the host loads the pad again from its settings
    Then the board holds the color of the "red" well at (60,60)

  # What draws again

  Scenario: A stroke on the board draws no well again
    Given the wells are watched
    When the pen strokes the board from (40,60) to (120,60)
    Then no well drew again

  Scenario: A drag of the tray does not draw the board again
    Given the tray is at (700,300) in a window of 1024 by 768
    And the pen laid the "red" well at (60,60) on the board
    And the board is watched
    When a finger drags from the "red" well by (-200,100)
    Then the board did not draw again
