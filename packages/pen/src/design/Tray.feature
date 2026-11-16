Feature: Tray

  The tray is the pen's palette. It floats over the page and holds sixteen
  wells in two rows, and one row of tools. A well holds a color, a brush, or
  the two, and it can hold options: the pressure, and the drop with wet
  paper. A brush is a width and an opacity.

  A tap on a well gives the pen what the well holds. A hold of the pen on a
  well opens its ring. The pen is then in the band of hues, on the well's
  color, and the circle goes down from the pen, or up when the window has no
  room below. Three discs inside the circle are the options: Clear, Line and
  More.

  The tray has a place in the window. A finger drags it, and the pen drags it
  by its grip. A hold of the pen on the page opens nothing. A finger tap on
  the page hides the tray, and the next one shows it. A tap that clears a
  selection keeps the tray.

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

  Scenario: A move out of the band opens the ring of strength
    Given the pen holds the "red" well
    When the pen moves out of the band, away from the circle
    Then the ring of strength is open

  Scenario: A lift inside the circle keeps the color of the well
    Given the pen holds the "red" well
    When the pen moves into the circle, beside the discs
    And the pen lifts
    Then the "red" well keeps what it held

  Scenario: The ring of an empty well starts from the pen's color
    Given the pen tapped the "blue" well
    When the pen holds the "empty" well
    Then the band shows the color of the "blue" well under the pen

  Scenario: A new color keeps the brush of the well
    Given the pen holds the "highlighter" well
    When the pen moves a quarter turn along the band
    And the pen lifts
    Then the "highlighter" well holds another hue
    And the "highlighter" well holds the width 16 at 35%

  # Clear empties the well

  Scenario: A lift on Clear removes all that the well holds
    Given the pen holds the "highlighter" well
    When the pen moves to "Clear"
    And the pen lifts
    Then the "highlighter" well is empty

  Scenario: A move away from Clear clears nothing
    Given the pen holds the "highlighter" well
    When the pen moves to "Clear"
    And the pen moves back to where it touched the well
    And the pen lifts
    Then the "highlighter" well holds the width 16 at 35%

  # Line gives the well a brush

  Scenario: Line on a color well starts from the pen's brush
    Given the pen is set to the width 3 at 100%
    And the pen holds the "red" well
    When the pen moves to "Line"
    And the pen lifts
    Then the "red" well holds the width 3 at 100%
    And the "red" well holds the color of the "red" well

  Scenario: Line on a well with a brush starts from that brush
    Given the pen is set to the width 3 at 100%
    And the pen holds the "brush 8" well
    When the pen moves to "Line"
    And the pen lifts
    Then the pen has the width 8 at 100%

  Scenario: The line shows where the pen touched Line
    Given the pen holds the "red" well
    When the pen moves to "Line"
    Then the line shows at the place of "Line"

  Scenario: The line stays there while the pen moves
    Given the pen holds the "red" well
    And the pen moved to "Line"
    When the pen moves up 48 px
    Then the line shows at the place of "Line"

  Scenario: Four steps up double the width
    Given the pen holds the "brush 8" well
    And the pen moved to "Line"
    When the pen moves up 36 px
    And the pen lifts
    Then the "brush 8" well holds the width 16 at 100%

  Scenario: A move to the side sets the opacity
    Given the pen holds the "brush 8" well
    And the pen moved to "Line"
    When the pen moves left 30 px
    And the pen lifts
    Then the "brush 8" well holds the width 8 at 90%

  Scenario: The width has no upper limit
    Given the pen holds the "brush 8" well
    And the pen moved to "Line"
    When the pen moves up 324 px
    And the pen lifts
    Then the "brush 8" well holds the width 4096 at 100%

  Scenario: The width does not go under 0.0625
    Given the pen holds the "brush 8" well
    And the pen moved to "Line"
    When the pen moves down 400 px
    And the pen lifts
    Then the "brush 8" well holds the width 0.0625 at 100%

  # More puts an option on the well

  Scenario: More opens the options ahead of the pen
    Given the pen holds the "red" well
    When the pen moves to "More"
    Then the options show around a point 12 px ahead of the pen

  Scenario: A lift on an option puts it on the well and on the pen
    Given the pen's pressure is set "on"
    And the pen holds the "red" well
    And the pen moved to "More"
    When the pen moves to "pressure off"
    And the pen lifts
    Then the "red" well has the pressure "off"
    And the pen's pressure is "off"

  Scenario: A lift on an option that the well has removes it from the well
    Given the "red" well is given the pressure "off"
    And the pen holds the "red" well
    And the pen moved to "More"
    When the pen moves to "pressure off"
    And the pen lifts
    Then the "red" well has no pressure

  Scenario: A lift beside the options changes nothing
    Given the pen holds the "red" well
    And the pen moved to "More"
    When the pen lifts
    Then the "red" well has no pressure

  Scenario: A well can hold only an option
    Given the pen holds the "empty" well
    And the pen moved to "More"
    When the pen moves to "pressure on"
    And the pen lifts
    Then the "empty" well has the pressure "on"
    And the "empty" well holds no color

  Scenario: Without wet paper, More has no drop
    Then the options of More are "pressure on, pressure off"

  Scenario: With wet paper, More has the three drops
    Given the host allows wet paper
    Then the options of More are "pressure on, pressure off, keep, clean, refill"

  # A well shows what it holds

  Scenario: An empty well shows a dot
    Then the "empty" well shows "a dot"

  Scenario: A color shows a square
    Then the "red" well shows "a square"

  Scenario: A brush shows a grey diagonal line
    Then the "brush 8" well shows "a diagonal line"

  Scenario: A color with a brush shows a horizontal line in the color
    Then the "highlighter" well shows "a horizontal line"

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

  Scenario: A tap on the eraser chooses it
    When the pen taps the tool "eraser"
    Then the tool is "eraser"

  Scenario: A second tap on the eraser brings the pen back
    Given the pen tapped the tool "eraser"
    When the pen taps the tool "eraser"
    Then the tool is "ink"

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

  Scenario: A tap on Settings opens the hand and the form
    When the pen taps the tool "settings"
    Then the row of settings holds "hand, form"

  Scenario: The row holds the theme when the host gives its switch
    Given the host gives the theme switch
    When the pen taps the tool "settings"
    Then the row of settings holds "hand, form, theme"

  Scenario: With wet paper, the row holds the water and the drop
    Given the host allows wet paper
    When the pen taps the tool "settings"
    Then the row of settings holds "hand, form, water, drop"

  Scenario: A tap on the hand changes the hand
    When the pen taps the switch "hand"
    Then the hand is "left"

  Scenario: A tap on the form changes the form
    When the pen taps the switch "form"
    Then the form is "hexagons"

  Scenario: Wet paper is off at the start
    Given the host allows wet paper
    Then the paper is "strokes"

  Scenario: A tap on the water makes the paper wet
    Given the host allows wet paper
    When the pen taps the switch "water"
    Then the paper is "wet"

  # The Teacher colors

  Scenario: A tap on the picker shows the Teacher colors
    When the pen taps the tool "picker"
    Then the picker is "T"

  Scenario: A tap on a Teacher color gives a color that follows the theme
    Given the pen tapped the tool "picker"
    When the pen taps the "red" well
    And the pen draws a line on the page
    Then the line has place 2 of Teacher

  Scenario: A hold on a Teacher color opens nothing
    Given the pen tapped the tool "picker"
    When the pen stays 400 ms on the "red" well
    Then no ring is open

  Scenario: The second row keeps its wells under Teacher
    Given the pen tapped the tool "picker"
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
    Given the pen held the "red" well
    And the pen moved to "Clear"
    And the pen lifted
    When the host loads the pad again from its settings
    Then the "red" well is empty

  # A finger tap on the page hides the tray

  Scenario: A finger tap on the page hides the tray
    When one finger taps the page
    Then the tray is hidden

  Scenario: A second finger tap shows the tray
    Given one finger tapped the page
    When one finger taps the page
    Then the tray shows

  Scenario: A shown tray is at the place it had
    Given the tray is at (700,16) in a window of 1024 by 768
    And a finger dragged from the "red" well by (-200,300)
    And one finger tapped the page
    When one finger taps the page
    Then the tray is at (500,316)

  Scenario: The pen on the page keeps the tray
    Given the pen touched the page
    When the pen lifts from the page
    Then the tray shows

  Scenario: A reload shows a hidden tray
    Given one finger tapped the page
    When the host loads the pad again from its settings
    Then the tray shows

  Scenario: A left hand mirrors the options of a well
    Given a left hand
    When the pen holds the "red" well
    Then More is at the left of Line, and Clear at its right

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

  Scenario: One step up from 1 gives 1.25
    Given the pen is set to the width 1 at 100%
    And the pen holds the "red" well
    And the pen moved to "Line"
    When the pen moves up 9 px
    And the pen lifts
    Then the "red" well holds the width 1.25 at 100%

  Scenario: One step down from 1 gives 0.875
    Given the pen is set to the width 1 at 100%
    And the pen holds the "red" well
    And the pen moved to "Line"
    When the pen moves down 9 px
    And the pen lifts
    Then the "red" well holds the width 0.875 at 100%

  Scenario: A width between two steps starts from the nearest
    Given the pen is set to the width 1.1 at 100%
    And the pen holds the "red" well
    And the pen moved to "Line"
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
    Given the pen tapped the tool "picker"
    And the pen tapped the "red" well
    And the pen drew 1 lines on the page
    When the page gives the purple "#112233ff"
    Then the line shows the color "#112233"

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

  Scenario: A wrong saved color reads as the text color
    Given the host saved the color "blue"
    When the host loads the pad again from its settings
    Then the pen has the color of the "text" well

  Scenario: A wrong saved well reads as empty
    Given the host saved the "red" well as "a number"
    When the host loads the pad again from its settings
    Then the "red" well is empty
