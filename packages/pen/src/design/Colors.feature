Feature: Colors

  I write in six colors. A stroke keeps its slot, 0 to 5, not a color:
  slot 0 is the theme's text and slot 1 its accent, so they follow the
  theme. Slots 2 to 5 are free colors, "#rrggbbaa", kept in the settings
  for every drawing: a change of one recolors every stroke of its slot.
  Six dots, bottom left on the pad, choose the slot the pen draws in; with
  a selection, a dot also gives the selection its slot. A long press on a
  free dot opens the browser's color picker.

  Background:
    Given a blank pad

  Scenario: A new pad has the six slots
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: A new pad draws in slot 0
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke is in slot 0

  Scenario: A stroke takes the current slot
    Given the dot 3 was tapped
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke is in slot 3

  Scenario: A tap on a dot chooses the slot for the next stroke
    When I tap the dot 2
    And the pen draws through "0,0 10,0 20,0"
    Then the current slot is 2
    And the last stroke is in slot 2

  Scenario: A tap on a dot gives the selection its slot
    Given the pen drew a stroke "a" through "100,100 200,100"
    And the pen drew a stroke "b" through "100,400 200,400"
    And one finger tapped (150,102)
    When I tap the dot 4
    Then the stroke "a" is in slot 4
    And the stroke "b" is in slot 0
    And the current slot is 4

  Scenario: A free color changed in the settings recolors its strokes
    Given the dot 2 was tapped
    And the pen drew through "0,0 10,0 20,0"
    When I pick "#123456" for the slot 2
    Then the last stroke paints "#123456ff"
    And the last stroke is in slot 2

  Scenario: A picked color keeps the slot's alpha
    Given the saved free colors are "#e5484d80 #3e8ef7ff #30a46cff #f5a524ff"
    When I pick "#123456" for the slot 2
    Then the slot 2 paints "#12345680"

  Scenario: A picked color is saved
    When I pick "#123456" for the slot 5
    And the pad reloads
    Then the slot 5 paints "#123456ff"

  Scenario: The dots 0 and 1 take no color
    When I pick "#123456" for the slot 1
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: Saved settings without colors read with the default colors
    Given the settings were saved without colors
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: Saved colors of a wrong shape read as the default colors
    Given the settings were saved with the colors "red"
    Then the slots paint "var(--white) var(--cyan) #e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: A wrong saved color reads as its default
    Given the saved free colors are "#e5484d80 blue 7 #f5a524ff"
    Then the slots paint "var(--white) var(--cyan) #e5484d80 #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: A stroke without a color reads as slot 0
    Given a stroke saved without a color
    Then that stroke is in slot 0

  Scenario: A stroke with a slot out of range reads as slot 0
    Given a stroke saved with the color 9
    Then that stroke is in slot 0

  Scenario: The colors of a PNG on a white page
    Given the saved free colors are "#123456ff #3e8ef7ff #30a46cff #f5a524ff"
    Then the slot 0 prints "#111111"
    And the slot 1 prints "#0d7797"
    And the slot 2 prints "#123456ff"

  Scenario: The pad shows six dots, the current one ringed
    Given the dot 3 was tapped
    And the pen drew through "0,0 10,0 20,0"
    Then the pad shows 6 dots
    And the dot 3 is ringed
    And the pad draws a stroke painted "#3e8ef7ff"
