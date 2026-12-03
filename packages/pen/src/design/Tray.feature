Feature: Tray

  The tray is the pen's palette. It floats over the page and holds sixteen
  wells in two rows, and one row of tools. A well holds a color, a brush, or
  the two, and it can hold options: the pressure, and the drop with wet
  paper. A brush is a width and an opacity.

  A tap on a well gives the pen what the well holds. A hold of the pen on a
  well opens its ring. The pen is then in the band of hues, on the well's
  color, and the circle goes down from the pen, or up when the window has no
  room below. The band is 56 px wide around a center of 36 px. A well with
  no color of its own opens its ring on a middle green. The center of the
  circle always shows the color under the pen, and the well shows it too,
  from the first move. A hold opens only colors. A double tap of the pen on a well
  opens its tools as six hexagons around the pen: wider at the top, then
  clockwise more, pressure, thinner, less and clear. The place where the pen
  enters wider, thinner, more or less is the start, and the move from the
  start sets the amount. In wider and thinner, up widens the line and down
  thins it; a move to the side does nothing. In more and less, up or right
  raises the opacity, and down or left lowers it. A left hand mirrors right
  and left.
  Every choice of the tray has this one form: a hexagon under the pen, and
  up to six hexagons glued around it. The band sets the hue. A crossing of an edge of the band, out of
  it or toward the center, opens a new ring for the next stage: the
  lightness, then the strength, then the hue again. The center of the new
  ring moves the width of the band along the line of the crossing, the way
  the pen goes, so the circle stays on the same side of the pen. The right
  of the pen's path always raises the value. The ring before goes away. No move goes back. Each crossing keeps the color that the pen
  reached. The strength is a share of the strongest one that fits the
  lightness and the hue: a new hue or a new lightness keeps that share, so
  a full color stays full.

  The tray has a place in the window. A finger drags it, and the pen drags it
  by its grip. A hold of the pen on the page opens nothing. A new pad starts
  with the tray hidden. A finger tap on the page shows the tray, and the
  next one hides it. The tray shows three rows above the finger, with the
  marked well over it: the pen is then right above the tray. With no marked well, the
  middle of the wells is over the finger. A reload keeps it hidden or shown. A tap that clears a
  selection keeps the tray.

  While lines are selected, a change of color or width goes to the selected
  lines only, and they show it while the pen moves. The pen and the wells
  keep their own. The tray shows the look of the selected lines and starts
  each change from it. When the selected lines differ, it starts from the
  pen. The line of a width shows at the zoom of the page: a width of 3 at
  zoom 2 is 6 px wide.

  The first tray holds the text color, the accent, red, blue and amber, then
  three brushes of width 1.5, 3 and 8, and a highlighter: amber, 16 wide, at
  35%. The scenarios name these wells "text", "accent", "red", "blue",
  "amber", "brush 1.5", "brush 3", "brush 8" and "highlighter". "empty" is
  the first empty well.

  Background:
    Given a blank pad with its first tray

  # A tap gives the pen what the well holds

  Scenario: A tap on a color gives the color and keeps the brush
    Given the pen is set to the width 3 at 100%
    When the pen taps the "red" well
    Then the pen has the color of the "red" well
    And the pen has the width 3 at 100%

  Scenario: A tap on a brush gives the brush and keeps the color
    Given the pen tapped the "red" well
    When the pen taps the "brush 8" well
    Then the pen has the width 8 at 100%
    And the pen has the color of the "red" well

  Scenario: A tap on a color with a brush gives the two
    When the pen taps the "highlighter" well
    Then the pen has the color of the "highlighter" well
    And the pen has the width 16 at 35%

  Scenario: A tap on an empty well puts the pen's color in it
    Given the pen tapped the "blue" well
    When the pen taps the "empty" well
    Then the "empty" well holds the color of the "blue" well
    And the "empty" well holds no brush

  Scenario: A tap on a well with the pressure off turns the pen's pressure off
    Given the pen's pressure is set "on"
    And the "brush 8" well is given the pressure "off"
    When the pen taps the "brush 8" well
    Then the pen's pressure is "off"

  Scenario: A tap on a well with no pressure keeps the pen's pressure
    Given the pen's pressure is set "on"
    When the pen taps the "red" well
    Then the pen's pressure is "on"

  Scenario: A tap on a color takes the pen back from the eraser
    Given the pen tapped the tool "eraser"
    When the pen taps the "red" well
    Then the tool is "ink"

  Scenario: A stroke after a tap has the color and the brush of the pen
    When the pen taps the "highlighter" well
    And the pen draws a line on the page
    Then the line has the color of the "highlighter" well
    And the line has the width 16 at 35%

  # A well has the outline when the pen has all that it holds

  Scenario: A color well has the outline after a tap on it
    When the pen taps the "red" well
    Then the "red" well has the outline

  Scenario: A color with a brush loses the outline when the width changes
    Given the pen tapped the "highlighter" well
    When the pen taps the "brush 8" well
    Then the "highlighter" well has no outline
    And the "brush 8" well has the outline

  # A hold of the pen opens the ring of the well

  Scenario: The ring opens after 150 ms
    When the pen stays 150 ms on the "red" well
    Then the ring of the "red" well is open

  Scenario: A touch shorter than 150 ms opens no ring
    When the pen stays 100 ms on the "red" well
    Then no ring is open

  Scenario: A finger opens the ring after 330 ms
    When a finger stays 200 ms on the "red" well
    Then no ring is open

  Scenario: The pen is in the middle of the band, on the well's color
    When the pen holds the "red" well
    Then the pen is in the middle of the band of hues
    And the band shows the color of the "red" well under the pen

  Scenario: The circle goes down from the pen
    Given the tray is at (700,16) in a window of 1024 by 768
    When the pen holds the "red" well
    Then the center of the circle is "under" the pen

  Scenario: The circle goes up when the window has no room below
    Given the tray is at (700,660) in a window of 1024 by 768
    When the pen holds the "red" well
    Then the center of the circle is "above" the pen

  Scenario: A lift with no move is a tap
    Given the pen tapped the "blue" well
    When the pen holds the "red" well
    And the pen lifts
    Then the pen has the color of the "red" well
    And the "red" well keeps what it held

  Scenario: A lift after a jitter is a tap
    Given the pen tapped the "blue" well
    When the pen holds the "text" well
    And the pen moves 3 px along the band
    And the pen lifts
    Then the pen has the color of the "text" well
    And the "text" well keeps what it held

  # The pen draws at the press

  Scenario: The dot shows at the press
    When the pen touches the page
    Then the page shows a dot under the pen

  Scenario: The line goes on from the dot
    Given the pen touched the page
    When the pen moves 40 px on the page and lifts
    Then the page has one line, from the place of the press

  Scenario: A touch with no move leaves one dot
    Given the pen touched the page
    When the pen lifts from the page
    Then the page has one dot

  # A move along the band changes the color

  Scenario: A move along the band changes the hue of the well and of the pen
    Given the pen holds the "red" well
    When the pen moves a quarter turn along the band
    And the pen lifts
    Then the "red" well holds another hue
    And the pen has the color of the "red" well

  Scenario: A move out of the band opens the ring of lightness
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    Then the ring of lightness is open

  Scenario: A move from the band into the circle opens the ring of lightness
    Given the pen holds the "red" well
    When the pen moves back through the inner edge of the ring
    Then the ring of lightness is open

  Scenario: A small move along the band changes the hue
    Given the pen holds the "red" well
    When the pen moves 10 px along the band
    And the pen lifts
    Then the "red" well holds another hue

  Scenario: The well shows the new color before the lift
    Given the pen holds the "red" well
    When the pen moves a quarter turn along the band
    Then the "red" well shows the color under the pen

  Scenario: A hold shows no option
    When the pen holds the "red" well
    Then the ring shows no disc

  Scenario: The ring of an empty well starts from a middle green
    Given the pen tapped the "blue" well
    When the pen holds the "empty" well
    Then the band shows a middle green under the pen

  Scenario: The ring of a well with only a brush starts from a middle green
    When the pen holds the "brush 8" well
    Then the band shows a middle green under the pen

  Scenario: The center of the ring is small and its band wide
    When the pen holds the "red" well
    Then the inner edge of the band is 36 px from the center of the circle
    And the outer edge of the band is 92 px from the center of the circle

  Scenario: A new color keeps the brush of the well
    Given the pen holds the "highlighter" well
    When the pen moves a quarter turn along the band
    And the pen lifts
    Then the "highlighter" well holds another hue
    And the "highlighter" well holds the width 16 at 35%

  # The selected color shows at the center of the ring

  Scenario: The center of the circle shows the well's color at the hold
    When the pen holds the "red" well
    Then the center of the circle shows the color of the "red" well

  Scenario: The selected color shows at the center of the circle
    Given the pen holds the "red" well
    When the pen moves a quarter turn along the band
    Then the selected color shows at the center of the circle

  Scenario: After a crossing, the selected color shows at the center of the new ring
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    Then the selected color shows at the center of the ring of lightness

  # Each crossing of an edge opens a new ring, and the ring before goes away

  Scenario: A move out of the band shows the ring of lightness alone
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    Then the band sets the "lightness"
    And one ring is open

  Scenario: A move back through the inner edge shows the ring of strength alone
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    And the pen moves back through the inner edge of the ring
    Then the band sets the "strength"
    And one ring is open

  Scenario: A third crossing shows the ring of hue
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    And the pen moves back through the inner edge of the ring
    And the pen moves on through the inner edge of the ring
    Then the band sets the "hue"
    And one ring is open

  Scenario: After a move out, the center of the new ring is behind the pen
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    Then the center of the ring is behind the pen, on the line of the crossing

  Scenario: After a move toward the center, the center of the new ring is ahead of the pen
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    And the pen moves back through the inner edge of the ring
    Then the center of the ring is ahead of the pen, on the line of the crossing

  Scenario: A move toward the center moves the center of the ring by the width of the band
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    And the pen moves back through the inner edge of the ring
    Then the center of the ring moved the width of the band

  Scenario: After a move toward the center, the right of the path still raises the value
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    And the pen moves back through the inner edge of the ring
    Then a step to the right of the path raises the strength

  Scenario: A crossing keeps the hue that the pen reached
    Given the pen holds the "red" well
    When the pen moves a quarter turn along the band
    And the pen moves out of the band, away from the circle
    And the pen moves back through the inner edge of the ring
    And the pen lifts
    Then the "red" well holds another hue

  Scenario: A crossing keeps the lightness that the pen reached
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    And the pen moves a quarter turn along the ring of lightness
    And the pen moves back through the inner edge of the ring
    And the pen lifts
    Then the "red" well holds another lightness
    And the "red" well holds the same hue

  Scenario: A new hue keeps its share of the strongest strength
    Given the pen holds the "blue" well
    When the pen moves a quarter turn along the band
    Then the selected color has the share of the strongest strength of the "blue" well

  Scenario: A new lightness keeps its share of the strongest strength
    Given the pen holds the "blue" well
    When the pen moves out of the band, away from the circle
    And the pen moves a quarter turn along the ring of lightness
    Then the selected color has the share of the strongest strength of the "blue" well

  # A double tap of the pen opens the tools of the well

  Scenario: A second touch within 300 ms opens the tools
    Given the pen tapped the "red" well
    When the pen touches the "red" well again after 200 ms
    Then the tools of the "red" well show "wider, more, pressure, thinner, less, clear"

  Scenario: The tools open with no color
    Given the pen tapped the "red" well
    When the pen touches the "red" well again after 200 ms
    Then no ring is open

  Scenario: A second touch after 300 ms opens no tools
    Given the pen tapped the "red" well
    When the pen touches the "red" well again after 400 ms
    Then no tools are open

  Scenario: A second touch on another well opens no tools
    Given the pen tapped the "red" well
    When the pen touches the "blue" well again after 200 ms
    Then no tools are open

  Scenario: A double tap with no move keeps what the well held
    Given the pen tapped the "red" well
    When the pen touches the "red" well again after 200 ms
    And the pen lifts
    Then the "red" well keeps what it held

  Scenario: The tools are hexagons around the pen
    Given the pen tapped the "red" well
    When the pen touches the "red" well again after 200 ms
    Then the tools are hexagons glued around the hexagon under the pen

  Scenario: The tools open around the middle of the well
    Given the pen tapped the "red" well
    When the pen touches the "red" well 10 px right of its middle after 200 ms
    Then the tools are hexagons glued around the middle of the "red" well

  Scenario: Clear is one of the hexagons around the pen
    When the pen opens the tools of the "red" well
    Then "clear" is glued to the hexagon under the pen

  Scenario: A double tap on an empty well leaves it empty
    Given the pen tapped the "empty" well
    When the pen touches the "empty" well again after 200 ms
    Then the "empty" well is empty

  Scenario: A double tap of a finger opens no tools
    Given a finger tapped the "red" well
    When a finger touches the "red" well again after 200 ms
    Then no tools are open

  Scenario: A double tap on a Teacher color opens nothing
    Given the picker shows the Teacher colors
    And the pen tapped the "red" well
    When the pen touches the "red" well again after 200 ms
    Then no tools are open

  # Clear empties the well

  Scenario: A lift on Clear removes all that the well holds
    Given the pen opened the tools of the "highlighter" well
    When the pen moves to "clear"
    And the pen lifts
    Then the "highlighter" well is empty

  Scenario: A move away from Clear clears nothing
    Given the pen opened the tools of the "highlighter" well
    When the pen moves to "clear"
    And the pen moves back to where it touched the well
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 35%

  # Wider, thinner, more and less give the well a brush

  Scenario: Wider on a color well starts from the pen's brush
    Given the pen is set to the width 3 at 100%
    And the pen opened the tools of the "red" well
    When the pen moves to "wider"
    And the pen lifts
    Then the "red" well holds the width 3 at 100%
    And the "red" well holds the color of the "red" well

  Scenario: Wider on a well with a brush starts from that brush
    Given the pen is set to the width 3 at 100%
    And the pen opened the tools of the "brush 8" well
    When the pen moves to "wider"
    And the pen lifts
    Then the pen has the width 8 at 100%

  Scenario: The line shows above the pen
    Given the tray is at (700,660) in a window of 1024 by 768
    And the pen opened the tools of the "red" well
    When the pen moves to "wider"
    Then the line shows above the pen

  Scenario: The line follows the pen
    Given the tray is at (700,660) in a window of 1024 by 768
    And the pen opened the tools of the "red" well
    And the pen moved to "wider"
    When the pen moves up 48 px
    Then the line shows above the pen

  Scenario: With no room above, the line shows left of the pen
    Given the tray is at (700,16) in a window of 1024 by 768
    And the pen opened the tools of the "red" well
    When the pen moves to "wider"
    Then the line shows left of the pen

  Scenario: With no room above, a left hand sees the line right of the pen
    Given a left hand
    And the tray is at (700,16) in a window of 1024 by 768
    And the pen opened the tools of the "red" well
    When the pen moves to "wider"
    Then the line shows right of the pen

  Scenario: Four steps in wider double the width
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    And the pen lifts
    Then the "brush 8" well holds the width 16 at 100%

  Scenario: A move to the side in wider keeps the width
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves left 36 px
    And the pen lifts
    Then the "brush 8" well holds the width 8 at 100%

  Scenario: A move down in wider thins the line
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves down 36 px
    And the pen lifts
    Then the "brush 8" well holds the width 4 at 100%

  Scenario: A move up in thinner widens the line
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "thinner"
    When the pen moves up 36 px
    And the pen lifts
    Then the "brush 8" well holds the width 16 at 100%

  Scenario: Four steps in thinner halve the width
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "thinner"
    When the pen moves down 36 px
    And the pen lifts
    Then the "brush 8" well holds the width 4 at 100%

  Scenario: The width has no upper limit
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 324 px
    And the pen lifts
    Then the "brush 8" well holds the width 4096 at 100%

  Scenario: The width does not go under 0.0625
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "thinner"
    When the pen moves down 400 px
    And the pen lifts
    Then the "brush 8" well holds the width 0.0625 at 100%

  Scenario: A move in wider keeps the opacity
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    And the pen lifts
    Then the "highlighter" well holds the width 32 at 35%

  Scenario: Two steps in less lower the opacity by 10%
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "less"
    When the pen moves left 18 px
    And the pen lifts
    Then the "brush 8" well holds the width 8 at 90%

  Scenario: Two steps in more raise the opacity by 10%
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "more"
    When the pen moves right 18 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 45%

  Scenario: The opacity does not go over 100%
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "more"
    When the pen moves right 400 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 100%

  Scenario: The opacity does not go under 10%
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "less"
    When the pen moves left 400 px
    And the pen lifts
    Then the "brush 8" well holds the width 8 at 10%

  Scenario: A move up in more raises the opacity
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "more"
    When the pen moves up 18 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 45%

  Scenario: A move down in more lowers the opacity
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "more"
    When the pen moves down 18 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 25%

  Scenario: A move right in less raises the opacity
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "less"
    When the pen moves right 18 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 45%

  Scenario: A move up and left keeps the opacity
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "more"
    When the pen moves up 18 px
    And the pen moves left 18 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 35%

  Scenario: A move down and right keeps the opacity
    Given the pen opened the tools of the "highlighter" well
    And the pen moved to "less"
    When the pen moves down 18 px
    And the pen moves right 18 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 35%

  Scenario: A left hand raises the opacity with a move left
    Given a left hand
    And the pen opened the tools of the "highlighter" well
    And the pen moved to "more"
    When the pen moves left 18 px
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 45%

  Scenario: A move from more into thinner still sets the opacity
    Given the pen opened the tools of the "brush 8" well
    And the pen moved to "more"
    When the pen moves to the place of "thinner"
    And the pen lifts
    Then the "brush 8" well holds the width 8 at less than 100%

  # Pressure turns the pressure of the well on or off

  Scenario: Pressure turns on the pressure of a well that the pen draws without it
    Given the pen's pressure is set "off"
    And the pen opened the tools of the "red" well
    When the pen moves to "pressure"
    And the pen lifts
    Then the "red" well has the pressure "on"
    And the pen's pressure is "on"

  Scenario: Pressure turns off the pressure that the well has on
    Given the "red" well is given the pressure "on"
    And the pen opened the tools of the "red" well
    When the pen moves to "pressure"
    And the pen lifts
    Then the "red" well has the pressure "off"

  Scenario: Pressure turns on the pressure that the well has off
    Given the "red" well is given the pressure "off"
    And the pen opened the tools of the "red" well
    When the pen moves to "pressure"
    And the pen lifts
    Then the "red" well has the pressure "on"

  Scenario: A lift beside the tools changes nothing
    Given the pen opened the tools of the "red" well
    When the pen lifts
    Then the "red" well has no pressure

  Scenario: A well can hold only the pressure
    Given the pen's pressure is set "off"
    And the pen opened the tools of the "empty" well
    When the pen moves to "pressure"
    And the pen lifts
    Then the "empty" well has the pressure "on"
    And the "empty" well holds no color

  # With wet paper, settings holds the pressure and the drop

  Scenario: With wet paper, settings takes the place of pressure
    Given the host allows wet paper
    When the pen opens the tools of the "red" well
    Then the tools of the "red" well show "wider, more, settings, thinner, less, clear"

  Scenario: A move to settings opens the pressure and the drop around it
    Given the host allows wet paper
    And the pen opened the tools of the "red" well
    When the pen moves to "settings"
    Then the hexagons around the pen show "pressure, drop"

  Scenario: A move to the drop opens its choices around it
    Given the host allows wet paper
    And the pen opened the tools of the "red" well
    And the pen moved to "settings"
    When the pen moves to "drop"
    Then the hexagons around the pen show "keep, clean, refill"

  # A well shows what it holds

  Scenario: An empty well shows a dot
    Then the "empty" well shows "a dot"

  Scenario: A color shows a square
    Then the "red" well shows "a square"

  Scenario: A brush shows a grey horizontal line
    Then the "brush 8" well shows "a horizontal line"

  Scenario: A color with a brush shows a diagonal line in the color
    Then the "highlighter" well shows "a diagonal line"

  Scenario: The thinnest line shows 1 px thick
    Then a width of 0.0625 shows a line 1 px thick

  Scenario: A width of 0.5 shows 1 px thick
    Then a width of 0.5 shows a line 1 px thick

  Scenario: A width of 1600 shows 14 px thick
    Then a width of 1600 shows a line 14 px thick

  Scenario: A wider line shows no thicker
    Then a width of 4096 shows a line 14 px thick

  Scenario: A thin width is written with no zero
    Then a width of 0.0625 is written ".0625"

  Scenario: A width is written as it is
    Then a width of 1.25 is written "1.25"

  Scenario: A width in the hundreds is written whole
    Then a width of 800 is written "800"

  Scenario: A width in the thousands is written with k
    Then a width of 1600 is written "1.6k"

  # The tools

  Scenario: The tools of the tray
    Then the tools are "undo, redo, eraser, paint, pressure, picker, settings"

  Scenario: Settings is the last cell of the row
    Then the tool "settings" is in the last column of the tray

  Scenario: Settings shows a circle of six dots
    Then the sign of "settings" is a circle of 6 dots

  Scenario: A tap on the eraser chooses it
    When the pen taps the tool "eraser"
    Then the tool is "eraser"

  Scenario: A second tap on the eraser brings the pen back
    Given the pen tapped the tool "eraser"
    When the pen taps the tool "eraser"
    Then the tool is "ink"

  Scenario: A hold on the eraser shows its width
    When the pen holds the tool "eraser"
    Then the line shows the width 12

  Scenario: A hold on the eraser shows the line above the pen
    Given the tray is at (700,660) in a window of 1024 by 768
    When the pen holds the tool "eraser"
    Then the line shows above the pen

  Scenario: A move up from a hold on the eraser widens it
    Given the pen held the tool "eraser"
    When the pen moves up 36 px
    And the pen lifts
    Then the eraser has the width 24

  Scenario: A move down from a hold on the eraser thins it
    Given the pen held the tool "eraser"
    When the pen moves down 36 px
    And the pen lifts
    Then the eraser has the width 6

  Scenario: A lift after a hold on the eraser chooses it
    Given the pen held the tool "eraser"
    When the pen lifts
    Then the tool is "eraser"
    And the eraser has the width 12

  Scenario: A hold on the eraser keeps it chosen
    Given the pen tapped the tool "eraser"
    And the pen held the tool "eraser"
    When the pen lifts
    Then the tool is "eraser"

  Scenario: The width of the eraser leaves the pen's brush
    Given the pen is set to the width 3 at 100%
    And the pen held the tool "eraser"
    When the pen moves up 36 px
    And the pen lifts
    Then the pen has the width 3 at 100%

  Scenario: A brush well keeps the eraser
    Given the pen tapped the tool "eraser"
    When the pen taps the "brush 8" well
    Then the tool is "eraser"

  Scenario: The host hears the eraser as the pen
    Given the pen tapped the tool "eraser"
    When the pen taps the "brush 8" well
    Then the host heard the tool "ink"

  Scenario: A tap on paint chooses the filled area
    When the pen taps the tool "paint"
    Then the tool is "paint"

  Scenario: A tap on the pressure turns the pen's pressure on or off
    Given the pen's pressure is set "on"
    When the pen taps the tool "pressure"
    Then the pen's pressure is "off"

  Scenario: A tap on undo takes the last stroke away
    Given the pen drew 1 lines on the page
    When the pen taps the tool "undo"
    Then the page is blank

  Scenario: A hold on undo repeats it
    Given the pen drew 3 lines on the page
    When the pen stays 700 ms on the tool "undo"
    Then the page is blank

  # Settings opens a row of switches

  Scenario: The row is closed at the start
    Then the row of settings is closed

  Scenario: A tap on Settings opens the hand
    When the pen taps the tool "settings"
    Then the row of settings holds "hand"

  Scenario: The row holds the theme when the host gives its switch
    Given the host gives the theme switch
    When the pen taps the tool "settings"
    Then the row of settings holds "hand, theme"

  Scenario: With wet paper, the row holds the water and the drop
    Given the host allows wet paper
    When the pen taps the tool "settings"
    Then the row of settings holds "hand, water, drop"

  Scenario: A tap on the hand changes the hand
    When the pen taps the switch "hand"
    Then the hand is "left"

  Scenario: Wet paper is off at the start
    Given the host allows wet paper
    Then the paper is "strokes"

  Scenario: A tap on the water makes the paper wet
    Given the host allows wet paper
    When the pen taps the switch "water"
    Then the paper is "wet"

  # The Picker cell opens the hexagons of the palettes

  Scenario: The Picker cell shows the sign of the ring at the start
    Then the Picker cell shows the sign "ring"

  Scenario: A tap on the Picker cell opens the hexagons of the palettes
    When the pen taps the tool "picker"
    Then the hexagons of the palettes show "teacher, ring, hexagon, palette"

  Scenario: The hexagons stay open after the tap
    When the pen taps the tool "picker"
    Then the hexagons of the palettes are open

  Scenario: The hexagons of the palettes are around the pen
    When the pen taps the tool "picker"
    Then the hexagons of the palettes are glued around the hexagon under the pen

  Scenario: A tap on a hexagon chooses its palette
    Given the pen tapped the tool "picker"
    When the pen taps the palette "hexagon"
    Then the picker is "P"

  Scenario: A tap on a hexagon closes the hexagons
    Given the pen tapped the tool "picker"
    When the pen taps the palette "hexagon"
    Then the hexagons of the palettes are closed

  Scenario: The Picker cell shows the sign of the chosen palette
    Given the pen tapped the tool "picker"
    When the pen taps the palette "teacher"
    Then the Picker cell shows the sign "teacher"

  Scenario: A move from the Picker cell to a hexagon and a lift chooses its palette
    When the pen touches the tool "picker"
    And the pen moves to the palette "teacher"
    And the pen lifts
    Then the picker is "T"

  Scenario: A tap beside the hexagons closes them and keeps the palette
    Given the pen tapped the tool "picker"
    When the pen taps the "red" well
    Then the hexagons of the palettes are closed
    And the picker is "R"

  Scenario: A finger chooses a palette too
    Given a finger tapped the tool "picker"
    When a finger taps the palette "hexagon"
    Then the picker is "P"

  # The hexagons of a choice are sober

  Scenario: The hexagons of the palettes have the background color of the tray
    When the pen taps the tool "picker"
    Then the hexagons of the palettes have the look "sober"

  Scenario: The hexagons of the tools have the background color of the tray
    When the pen opens the tools of the "red" well
    Then the hexagons of the tools have the look "sober"

  # All colors (P): hexagons open under the pen

  Scenario: Under All colors, a hold opens six hexagons around the pen
    Given the picker shows All colors
    When the pen holds the "red" well
    Then six hexagons are open around the pen
    And the hexagon under the pen shows the color of the "red" well

  Scenario: A stroke to a hexagon gives its color to the well and to the pen
    Given the picker shows All colors
    And the pen holds the "red" well
    When the pen moves to the hexagon at the top
    And the pen lifts
    Then the "red" well holds the color of that hexagon
    And the pen has the color of the "red" well

  Scenario: The hexagons open again around the hexagon that the pen reached
    Given the picker shows All colors
    And the pen holds the "red" well
    When the pen moves to the hexagon at the top
    Then six hexagons are open around the pen

  Scenario: The hexagons open again as soon as the pen enters a hexagon
    Given the picker shows All colors
    And the pen holds the "red" well
    When the pen moves just past the edge of the hexagon at the top
    Then six hexagons are open around the hexagon at the top

  Scenario: Under All colors, a well with a color opens the six start colors
    Given the picker shows All colors
    When the pen holds the "red" well
    Then the six hexagons show "red, yellow, green, cyan, blue, magenta"

  Scenario: Under All colors, a lift with no move is a tap
    Given the picker shows All colors
    And the pen tapped the "blue" well
    When the pen holds the "red" well
    And the pen lifts
    Then the pen has the color of the "red" well
    And the "red" well keeps what it held

  Scenario: Under All colors, a hold shows no option
    Given the picker shows All colors
    When the pen holds the "highlighter" well
    Then the ring shows no disc

  Scenario: Under All colors, an empty well opens the six start colors
    Given the picker shows All colors
    When the pen holds the "empty" well
    Then the six hexagons show "red, yellow, green, cyan, blue, magenta"

  Scenario: A stroke to a start color gives it to the empty well
    Given the picker shows All colors
    And the pen holds the "empty" well
    When the pen moves to the hexagon at the top
    And the pen lifts
    Then the "empty" well holds the start color "red"

  Scenario: The hexagons around a start color move it by one value
    Given the picker shows All colors
    And the pen holds the "empty" well
    When the pen moves to the hexagon at the top
    Then the hexagon at the top is lighter than the start color "red"

  Scenario: A reload keeps All colors
    Given the picker shows All colors
    When the host loads the pad again from its settings
    Then the picker is "P"

  # The Teacher colors

  Scenario: A tap on a Teacher color gives a color that follows the theme
    Given the picker shows the Teacher colors
    When the pen taps the "red" well
    And the pen draws a line on the page
    Then the line has place 2 of Teacher

  Scenario: A hold on a Teacher color opens nothing
    Given the picker shows the Teacher colors
    When the pen stays 400 ms on the "red" well
    Then no ring is open

  Scenario: The second row keeps its wells under Teacher
    Given the picker shows the Teacher colors
    When the pen taps the "brush 8" well
    Then the pen has the width 8 at 100%

  # The tray has a place in the window

  Scenario: A finger drags the tray from a well
    Given the tray is at (700,16) in a window of 1024 by 768
    When a finger drags from the "red" well by (-200,300)
    Then the tray is at (500,316)

  Scenario: The pen drags the tray by its grip
    Given the tray is at (700,16) in a window of 1024 by 768
    When the pen drags from the grip by (-200,300)
    Then the tray is at (500,316)

  Scenario: A pen drag from a well does not move the tray
    Given the tray is at (700,16) in a window of 1024 by 768
    When the pen drags from the "red" well by (-200,300)
    Then the tray is at (700,16)

  Scenario: The tray stops at the edge of the window
    Given the tray is at (700,16) in a window of 1024 by 768
    When a finger drags from the "red" well by (-900,900)
    Then the tray is at (0,660)

  Scenario: A smaller window brings the tray back in
    Given the tray is at (700,600) in a window of 1024 by 768
    When the window becomes 800 by 600
    Then the tray is at (494,492)

  Scenario: A wide window again lets the tray leave the left edge
    Given the tray is at (700,16) in a window of 1024 by 768
    And the window becomes 200 by 768
    And the window becomes 1024 by 768
    When a finger drags from the "red" well by (300,0)
    Then the tray is at (300,16)

  Scenario: A drag draws no well again
    Given the tray is at (700,16) in a window of 1024 by 768
    And the wells are watched
    When a finger drags from the "red" well by (-200,300)
    Then no well drew again

  Scenario: A new color draws only its well again
    Given the wells are watched
    And the pen holds the "red" well
    When the pen moves a quarter turn along the band
    And the pen lifts
    Then only the "red" well drew again

  Scenario: The host hears the place at the lift
    Given the tray is at (700,16) in a window of 1024 by 768
    When a finger drags from the "red" well by (-200,300)
    Then the host heard the place (500,316) once

  Scenario: The place stays across a reload
    Given the tray is at (700,16) in a window of 1024 by 768
    And a finger dragged from the "red" well by (-200,300)
    When the host loads the pad again from its settings
    Then the tray is at (500,316)

  Scenario: The wells stay across a reload
    Given the pen opened the tools of the "red" well
    And the pen moved to "clear"
    And the pen lifted
    When the host loads the pad again from its settings
    Then the "red" well is empty

  # A finger tap on the page shows the tray or hides it

  Scenario: A new pad starts with the tray hidden
    Then the tray is hidden

  Scenario: A finger tap on the page shows the tray
    When one finger taps the page
    Then the tray shows

  Scenario: A second finger tap hides the tray
    Given one finger tapped the page
    When one finger taps the page
    Then the tray is hidden

  # The host may take a finger tap, at its point of the pad, for a place of
  # its own: lea shows the question of a box. The tray then stays as it is.

  Scenario: A tap that the host takes keeps the tray
    Given the host takes the finger taps
    When one finger taps the page
    Then the tray is hidden
    And the host has the tap at (300,400)

  # The tray shows above the finger, with the marked well over it

  Scenario: The tray shows above the finger with the marked well over it
    Given the tray is at (700,16) in a window of 1024 by 768
    And the pen tapped the "red" well
    When one finger taps the page at (300,400)
    Then the tray is at (210,184)

  Scenario: A left hand shows the marked well over the finger
    Given the tray is at (700,16) in a window of 1024 by 768
    And a left hand
    And the pen tapped the "red" well
    When one finger taps the page at (300,400)
    Then the tray is at (192,184)

  Scenario: With no marked well the middle of the wells is over the finger
    Given the tray is at (700,16) in a window of 1024 by 768
    And the pen tapped the tool "eraser"
    When one finger taps the page at (300,400)
    Then the tray is at (156,184)

  Scenario: The tray shows above the finger in a pane away from the corner
    Given the tray is at (700,16) in a window of 1024 by 768
    And the pane is at (100,50) in the window
    And the pen tapped the "red" well
    When one finger taps the page at (300,400)
    Then the tray is at (310,234)

  Scenario: The tray shows inside the window
    Given the tray is at (700,16) in a window of 1024 by 768
    And the pen tapped the "red" well
    When one finger taps the page at (20,50)
    Then the tray is at (0,0)

  Scenario: A tap that hides the tray keeps its place
    Given the tray is at (700,16) in a window of 1024 by 768
    And the pen tapped the "red" well
    And one finger tapped the page at (300,400)
    When one finger taps the page at (600,600)
    Then the tray is hidden
    And the tray is at (210,184)

  Scenario: The pen on the page keeps the tray
    Given one finger tapped the page
    And the pen touched the page
    When the pen lifts from the page
    Then the tray shows

  Scenario: A reload keeps a hidden tray
    Given one finger tapped the page
    And one finger tapped the page
    When the host loads the pad again from its settings
    Then the tray is hidden

  Scenario: A reload keeps a shown tray
    Given one finger tapped the page
    When the host loads the pad again from its settings
    Then the tray shows

  Scenario: A left hand mirrors the options of a well
    Given a left hand
    When the pen opens the tools of the "red" well
    Then the tools are the mirror of the tools of a right hand

  # The first tray

  Scenario: The first row holds five colors
    Then the wells 1 to 5 hold a color and no brush

  Scenario: The second row holds three brushes and the highlighter
    Then the "brush 1.5" well holds the width 1.5 at 100%
    And the "brush 3" well holds the width 3 at 100%
    And the "brush 8" well holds the width 8 at 100%
    And the "highlighter" well holds the width 16 at 35%

  Scenario: The other wells are empty
    Then 7 wells are empty

  Scenario: The text color follows the theme
    Given the pen tapped the "text" well
    And the pen drew 1 lines on the page
    When the theme becomes dark
    Then the line has the text color of the dark theme

  # The width steps

  Scenario: One step in wider from 1 gives 1.25
    Given the pen is set to the width 1 at 100%
    And the pen opened the tools of the "red" well
    And the pen moved to "wider"
    When the pen moves up 9 px
    And the pen lifts
    Then the "red" well holds the width 1.25 at 100%

  Scenario: One step in thinner from 1 gives 0.875
    Given the pen is set to the width 1 at 100%
    And the pen opened the tools of the "red" well
    And the pen moved to "thinner"
    When the pen moves down 9 px
    And the pen lifts
    Then the "red" well holds the width 0.875 at 100%

  Scenario: A width between two steps starts from the nearest
    Given the pen is set to the width 1.1 at 100%
    And the pen opened the tools of the "red" well
    And the pen moved to "wider"
    When the pen moves up 9 px
    And the pen lifts
    Then the "red" well holds the width 1.25 at 100%

  # A stroke keeps what it was drawn with

  Scenario: A new pad draws in the text color
    When the pen draws a line on the page
    Then the line has the color of the "text" well

  Scenario: A new brush serves only the strokes after it
    Given the pen tapped the "brush 3" well
    And the pen drew 1 lines on the page
    When the pen taps the "brush 8" well
    Then the line has the width 3 at 100%

  Scenario: A new color serves only the strokes after it
    Given the pen tapped the "red" well
    And the pen drew 1 lines on the page
    When the pen taps the "blue" well
    Then the line has the color of the "red" well

  Scenario: A Teacher stroke takes the color of the page
    Given the picker shows the Teacher colors
    And the pen tapped the "red" well
    And the pen drew 1 lines on the page
    When the page gives the purple "#112233ff"
    Then the line shows the color "#112233"

  # A change with a selection goes to the selected strokes

  Scenario: A tap on a color gives the color to the selected line
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    When the pen taps the "red" well
    Then the first line has the color of the "red" well

  Scenario: A line that is not selected keeps its color
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    When the pen taps the "red" well
    Then the second line has the color of the "text" well

  Scenario: A tap on a color keeps the width of the selected line
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And the pen tapped the "brush 8" well
    And a finger circled the first line
    When the pen taps the "red" well
    Then the first line has the width 3 at 100%

  Scenario: A tap on a brush gives the width to the selected line
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    When the pen taps the "brush 8" well
    Then the first line has the width 8 at 100%

  Scenario: A tap on a brush keeps the color of the selected line
    Given the pen tapped the "red" well
    And the pen drew 2 lines on the page
    And the pen tapped the "blue" well
    And a finger circled the first line
    When the pen taps the "brush 8" well
    Then the first line has the color of the "red" well

  Scenario: A new color keeps the opacity of the selected line
    Given the pen tapped the "highlighter" well
    And the pen drew 2 lines on the page
    And the pen tapped the "brush 3" well
    And a finger circled the first line
    When the pen taps the "red" well
    Then the first line has the width 16 at 35%

  Scenario: A color set on the ring goes to the selected line
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen held the "red" well
    When the pen moves a quarter turn along the band
    And the pen lifts
    Then the first line has the color the pen reached

  Scenario: A width set with wider goes to the selected line
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    And the pen lifts
    Then the first line has the width 6 at 100%

  Scenario: The line stays selected after a change
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    When the pen taps the "red" well
    Then the first line is selected

  Scenario: Undo gives back the color of the selected line
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen tapped the "red" well
    When the pen taps the tool "undo"
    Then the first line has the color of the "text" well

  Scenario: A double tap on a well with a selection keeps the selected line as it was
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    When the pen opens the tools of the "brush 8" well
    Then the first line has the width 3 at 100%

  # The selected strokes change while the pen moves

  Scenario: A move on the ring shows its color on the selected line
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen held the "red" well
    When the pen moves a quarter turn along the band
    Then the first line has the color under the pen

  Scenario: A move in wider shows the width on the selected line
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    Then the first line has the width 6 at 100%

  Scenario: A move in less shows the opacity on the selected line
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "less"
    When the pen moves down 18 px
    Then the first line has the width 3 at 90%

  Scenario: A move in wider keeps the line that is not selected
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    Then the second line has the width 3 at 100%

  Scenario: One undo gives back the width from before a move in wider
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    And the pen moved up 36 px
    And the pen lifted
    When the pen taps the tool "undo"
    Then the first line has the width 3 at 100%

  Scenario: A cancel of the pen gives the selected line back its color
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen held the "red" well
    And the pen moved a quarter turn along the band
    When the browser cancels the pen
    Then the first line has the color of the "text" well

  # A change with a selection keeps the pen

  Scenario: A tap on a color with a selection keeps the pen's color
    Given the pen tapped the "blue" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    When the pen taps the "red" well
    Then the pen has the color of the "blue" well

  Scenario: A width set with a selection keeps the pen's width
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    And the pen lifts
    Then the pen has the width 3 at 100%

  Scenario: A width set with a selection keeps the brush of the well
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    And the pen lifts
    Then the "brush 8" well holds the width 8 at 100%

  Scenario: A color set on the ring with a selection keeps the color of the well
    Given the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen held the "red" well
    When the pen moves a quarter turn along the band
    And the pen lifts
    Then the "red" well keeps what it held

  # The tray shows the look of the selected strokes

  Scenario: The well with the look of the selected line has the outline
    Given the pen tapped the "red" well
    And the pen drew 2 lines on the page
    And the pen tapped the "blue" well
    When a finger circles the first line
    Then the "red" well has the outline

  Scenario: The pen's well has no outline when the selected line differs
    Given the pen tapped the "red" well
    And the pen drew 2 lines on the page
    And the pen tapped the "blue" well
    When a finger circles the first line
    Then the "blue" well has no outline

  Scenario: Wider starts from the pen's width when the selected lines differ
    Given the pen tapped the "brush 3" well
    And the pen drew 1 lines on the page
    And the pen tapped the "brush 8" well
    And the pen drew 1 lines on the page
    And the pen tapped the "brush 1.5" well
    And a finger circled the first two lines
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    And the pen lifts
    Then the second line has the width 3 at 100%

  Scenario: A tap that clears the selection gives the outline back to the pen's color
    Given the pen tapped the "blue" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen tapped the "red" well
    When one finger taps the page
    Then the "blue" well has the outline

  Scenario: A tap that clears the selection gives the outline back to the pen's brush
    Given the pen tapped the "brush 3" well
    And the pen drew 2 lines on the page
    And a finger circled the first line
    And the pen opened the tools of the "brush 8" well
    And the pen moved to "wider"
    And the pen moved up 36 px
    And the pen lifted
    When one finger taps the page
    Then the "brush 3" well has the outline

  # The line of a width shows at the zoom of the page

  Scenario: At zoom 2, the line of a width 3 is 6 px wide
    Given the page is zoomed to 2
    And the pen opened the tools of the "brush 3" well
    When the pen moves to "wider"
    Then the line above the pen is 6 px wide

  Scenario: At zoom 0.5, the line of a width 1.5 is 0.75 px wide
    Given the page is zoomed to 0.5
    And the pen opened the tools of the "brush 1.5" well
    When the pen moves to "thinner"
    Then the line above the pen is 0.75 px wide

  Scenario: At zoom 2, the line of the eraser is twice its width
    Given the page is zoomed to 2
    When the pen holds the tool "eraser"
    Then the line above the pen is 24 px wide

  Scenario: A width set at zoom 2 keeps its width on the page
    Given the page is zoomed to 2
    And the pen opened the tools of the "brush 3" well
    And the pen moved to "wider"
    When the pen moves up 36 px
    And the pen lifts
    Then the "brush 3" well holds the width 6 at 100%

  # What a reload keeps

  Scenario: A reload keeps the pen's color
    Given the pen tapped the "red" well
    When the host loads the pad again from its settings
    Then the pen has the color of the "red" well

  Scenario: A reload keeps the pen's brush
    Given the pen tapped the "highlighter" well
    When the host loads the pad again from its settings
    Then the pen has the width 16 at 35%

  Scenario: A reload keeps the paint tool
    Given the pen tapped the tool "paint"
    When the host loads the pad again from its settings
    Then the tool is "paint"

  Scenario: A reload ends the eraser
    Given the pen tapped the tool "eraser"
    When the host loads the pad again from its settings
    Then the tool is "ink"

  Scenario: A reload keeps the width of the eraser
    Given the pen held the tool "eraser"
    And the pen moved up 36 px
    And the pen lifted
    When the host loads the pad again from its settings
    Then the eraser has the width 24

  Scenario: A wrong saved color reads as the text color
    Given the host saved the color "blue"
    When the host loads the pad again from its settings
    Then the pen has the color of the "text" well

  Scenario: A wrong saved well reads as empty
    Given the host saved the "red" well as "a number"
    When the host loads the pad again from its settings
    Then the "red" well is empty
