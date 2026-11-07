Feature: Colors

  I write in six colors. A stroke keeps its slot, 0 to 5, not a color:
  slot 0 is the theme's text and slot 1 its accent, so they follow the
  theme. Slots 2 to 5 are free colors, "#rrggbbaa", kept in the settings
  for every drawing: a change of one recolors every stroke of its slot.

  The dots are hidden. One finger held still for half a second shows the
  six dots in a circle around it. A tap on a dot chooses the slot the pen
  draws in, gives it to the selection, and closes the circle. A tap away
  from the dots, or the pen, closes it. A long press on a free dot opens
  the browser's color picker for its slot.

  The host gives the pad its settings, and hears every change of them. The
  pad keeps no storage of its own.

  Background:
    Given a blank pad

  # ── The slots ──────────────────────────────────────────────────────────

  Scenario: A new pad has the six slots
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: A new pad draws in slot 0
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke is in slot 0

  Scenario: A stroke takes the current slot
    Given the dot 3 was chosen
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke is in slot 3

  # ── The circle ─────────────────────────────────────────────────────────

  Scenario: A new pad shows no dots
    Then the pad shows 0 dots

  Scenario: One finger held still shows the circle around it
    When one finger holds still at (300,300)
    Then the pad shows 6 dots
    And the circle is around (300,300)

  Scenario: The circle rings the current slot
    Given the dot 3 was chosen
    When one finger holds still at (300,300)
    Then the dot 3 is ringed

  Scenario: A finger that moves before the half second shows no circle
    When one finger moves from (300,300) to (400,300) and stays down for half a second
    Then the pad shows 0 dots

  Scenario: The circle stays open after the finger lifts
    When one finger holds still at (300,300) and lifts
    Then the pad shows 6 dots

  Scenario: A finger held still on a stroke selects nothing
    Given the pen drew a stroke "a" through "100,100 200,100"
    When one finger holds still at (150,102) and lifts
    Then nothing is selected
    And the pad shows 6 dots

  Scenario: A tap on a dot chooses the slot and closes the circle
    Given one finger held still at (300,300)
    When I tap the dot 2
    And the pen draws through "0,0 10,0 20,0"
    Then the current slot is 2
    And the last stroke is in slot 2
    And the pad shows 0 dots

  Scenario: A tap on a dot gives the selection its slot
    Given the pen drew a stroke "a" through "100,100 200,100"
    And the pen drew a stroke "b" through "100,400 200,400"
    And one finger tapped (150,102)
    And one finger held still at (300,300)
    When I tap the dot 4
    Then the stroke "a" is in slot 4
    And the stroke "b" is in slot 0
    And the current slot is 4

  Scenario: A tap away from the dots only closes the circle
    Given the pen drew a stroke "a" through "100,100 200,100"
    And one finger tapped (150,102)
    And one finger held still at (300,300)
    When one finger taps (600,600)
    Then the pad shows 0 dots
    And the stroke "a" is selected
    And the current slot is 0

  Scenario: The pen closes the circle and writes
    Given one finger held still at (300,300)
    When the pen draws through "0,0 10,0 20,0"
    Then the pad shows 0 dots
    And the last stroke is in slot 0

  # ── A free color ───────────────────────────────────────────────────────

  Scenario: A picked color recolors its strokes
    Given the dot 2 was chosen
    And the pen drew through "0,0 10,0 20,0"
    When I pick "#123456" for the slot 2
    Then the last stroke paints "#123456ff"
    And the last stroke is in slot 2

  Scenario: A picked color keeps the slot's alpha
    Given the host's free colors are "#e5484d80 #3e8ef7ff #30a46cff #f5a524ff"
    When I pick "#123456" for the slot 2
    Then the slot 2 paints "#12345680"

  Scenario: The dots 0 and 1 take no color
    When I pick "#123456" for the slot 1
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"
    And the host heard no change

  # ── The host ───────────────────────────────────────────────────────────

  Scenario: A picked color reaches the host
    When I pick "#123456" for the slot 5
    Then the host heard the slot 5 paint "#123456ff"

  Scenario: A new width reaches the host
    When I set the width to 3
    Then the host heard the width 3

  Scenario: A pad made with the host's settings paints its colors
    Given the host's free colors are "#123456ff #3e8ef7ff #30a46cff #f5a524ff"
    Then the slot 2 paints "#123456ff"

  Scenario: Host settings without colors read with the default colors
    Given the host's settings hold no colors
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: Host colors of a wrong shape read as the default colors
    Given the host's settings hold the colors "red"
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: A wrong host color reads as its default
    Given the host's free colors are "#e5484d80 blue 7 #f5a524ff"
    Then the slots paint "var(--white) var(--cyan) #e5484d80 #3e8ef7ff #30a46cff #f5a524ff"

  # ── Strokes and print ──────────────────────────────────────────────────

  Scenario: A stroke without a color reads as slot 0
    Given a stroke saved without a color
    Then that stroke is in slot 0

  Scenario: A stroke with a slot out of range reads as slot 0
    Given a stroke saved with the color 9
    Then that stroke is in slot 0

  Scenario: The colors of a PNG on a white page
    Given the host's free colors are "#123456ff #3e8ef7ff #30a46cff #f5a524ff"
    Then the slot 0 prints "#111111"
    And the slot 1 prints "#0d7797"
    And the slot 2 prints "#123456ff"

  Scenario: The pad draws a stroke in its slot's color
    Given the dot 3 was chosen
    When the pen draws through "0,0 10,0 20,0"
    Then the pad draws a stroke painted "#3e8ef7ff"
