Feature: Colors

  A new stroke takes a lane of the first ring. The pen held still for a third
  of a second opens the rings around it, and the lift chooses. The stroke of
  that contact goes away. A finger held still opens nothing. A new touch of
  the pen closes the rings.

  The host gives the pad its settings, and hears every change of them. The
  pad keeps no storage of its own.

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

  Scenario: The rings close when the pen lifts
    When the pen holds still at (300,300) and lifts
    Then the pad shows no rings
    And the pad has no stroke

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
