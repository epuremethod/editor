Feature: Colors

  A new stroke takes a lane of the first ring. The pen held still for a third
  of a second opens the rings around it, and the lift chooses. A lift that
  entered no cell leaves the dot of that contact, and a lift that entered one
  leaves no stroke. A finger held still opens nothing. A new touch of the pen
  closes the rings.

  The host gives the pad its settings, and hears every change of them. The
  pad keeps no storage of its own. The settings hold the current choice: the
  lane, the Compass color and the tool. A reload keeps them, but it ends the
  eraser.

  A stroke keeps the color and the width it was drawn with. All six lanes are
  free.

  Background:
    Given a blank pad

  Scenario: A new pad draws in lane 0
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke is in lane 0

  Scenario: A new pad shows no rings
    Then the pad shows no rings

  Scenario: The pen held still opens the rings around it
    When the pen holds still at (300,300)
    Then the rings are around (300,300)
    And the pad has no stroke

  Scenario: A pen that moves before the hold opens no rings
    When the pen moves from (300,300) to (400,300) and stays down for a third of a second
    Then the pad shows no rings

  Scenario: A lift with no action leaves a dot
    When the pen holds still at (300,300) and lifts
    Then the pad shows no rings
    And the last stroke is in lane 0

  Scenario: A finger held still opens no rings
    When one finger holds still at (300,300)
    Then the pad shows no rings

  Scenario: The pen closes the rings and writes
    Given the pen held still at (300,300)
    When the pen draws through "0,0 10,0 20,0"
    Then the pad shows no rings
    And the last stroke is in lane 0

  Scenario: A new width reaches the host
    When I set the width to 3
    Then the host heard the width 3

  Scenario: A pad made with the host's settings keeps its colors
    Given the host's free colors are "#123456ff #3e8ef7ff #30a46cff #f5a524ff"
    Then the free colors read "#123456ff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: Host settings without colors read with the default colors
    Given the host's settings hold no colors
    Then the free colors read "#e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: Host colors of a wrong shape read as the default colors
    Given the host's settings hold the colors "red"
    Then the free colors read "#e5484dff #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: A wrong host color reads as its default
    Given the host's free colors are "#e5484d80 blue 7 #f5a524ff"
    Then the free colors read "#e5484d80 #3e8ef7ff #30a46cff #f5a524ff"

  Scenario: A new width serves only the strokes after it
    Given I set the width to 2
    And the pen drew through "0,0 10,0 20,0"
    When I set the width to 3
    And the pen draws through "0,30 10,30 20,30"
    Then the first stroke is 2 wide
    And the last stroke is 3 wide

  Scenario: A new lane color serves only the strokes after it
    Given the pen drew in lane 2 through "0,0 10,0 20,0"
    When lane 2 takes the color "#123456ff"
    And the pen draws in lane 2 through "0,30 10,30 20,30"
    Then the first stroke shows "#e5484dff"
    And the last stroke shows "#123456ff"

  Scenario: The text lane opens a deeper level
    Given the host's color input is "rings"
    And the pen held still at (300,300)
    When the pen goes through lane 0 and on
    Then a deeper level is open

  Scenario: A Teacher stroke takes the contrast color of the page
    Given the page gives the contrast color "#f694ff"
    And the pen chose place 4 of Teacher
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke shows "#f694ffff"
    And the fifth color of the ring is "#f694ffff"
    And the last stroke stores "#0e7896ff"

  Scenario: A Teacher stroke takes the orange of the page
    Given the page gives the orange "#e8590c"
    And the pen chose place 3 of Teacher
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke shows "#e8590cff"
    And the last stroke stores "#ff7438ff"

  Scenario: A Teacher stroke keeps its stored color on a page with no token
    Given the pen chose place 4 of Teacher
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke shows "#0e7896ff"

  Scenario: A stroke in the first Teacher color follows the theme
    Given the pen chose place 0 of Teacher
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke shows "#121212ff" on a light page
    And the last stroke shows "#e8e8e8ff" on a dark page

  Scenario: A reload keeps the chosen lane
    Given the host's color input is "rings"
    And the pen held still at (300,300)
    And the pen went through lane 3 and lifted
    When the pad is made again from what the host saved
    And the pen draws through "0,0 10,0 20,0"
    Then the last stroke is in lane 3

  Scenario: A reload keeps the chosen Teacher place
    Given the pen chose place 4 of Teacher
    When the pad is made again from what the host saved
    And the pen draws through "0,0 10,0 20,0"
    Then the last stroke shows "#0e7896ff"

  Scenario: A reload keeps the paint tool
    Given the pen chose the paint tool
    When the pad is made again from what the host saved
    Then the tool is "paint"

  Scenario: A reload ends the eraser
    Given the pen chose the eraser
    When the pad is made again from what the host saved
    Then the tool is "ink"

  Scenario: A saved lane outside the six reads as lane 0
    Given the host's saved lane is 9
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke is in lane 0

  Scenario: A saved Compass color of a wrong shape reads as none
    Given the host's saved Compass color is "red"
    Then the pad has no Compass color
