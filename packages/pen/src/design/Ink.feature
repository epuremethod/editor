Feature: Ink

  I write with the pencil. While the pen writes, the line goes exactly
  where the pen goes: a part already drawn never moves. When the pen
  lifts, the stroke is fitted to its size. The fit finds the corners and
  keeps them sharp, then fits smooth curves between them. Every raw point
  stays near the curve: within the tolerance, which is "smoothing" times
  the stroke's diagonal, between 0.3 and 3 pad units. So a small "2" keeps
  its detail, and a large Σ loses its tremor. The raw points stay, and a
  new setting fits all the strokes again from them.

  A list of points is written "x,y x,y …", in pad units. The settings are
  sliders and words, so I need no keyboard.

  Background:
    Given a blank pad

  Scenario: A pen stroke becomes one stroke with its raw points
    When the pen draws through "0,0 10,0 20,0"
    Then the pad has 1 stroke
    And the stroke keeps the raw points "0,0 10,0 20,0"

  Scenario: While the pen writes, a drawn part never moves
    When the pen writes through "0,0 10,5 20,0 30,5 40,0 50,5" without lifting
    Then each new point leaves the line drawn before it as it was
    And the live line ends at (50,5)

  Scenario: A small stroke keeps a small bump
    Given the setting "smoothing" is 0.02
    When the pen draws a line 10 long with a bump of 0.5 in its middle
    Then the fitted line rises at least 0.2 at the bump

  Scenario: A large stroke loses a bump of the same kind
    Given the setting "smoothing" is 0.02
    When the pen draws a line 200 long with a bump of 2 in its middle
    Then the fitted line rises less than 1 at the bump

  Scenario: Every raw point stays near the fitted line
    Given the setting "smoothing" is 0.02
    When the pen draws a wave 200 long with a tremor of 1
    Then every raw point is within 1.5 times the tolerance of the fitted line

  Scenario: A corner stays sharp
    When the pen draws a V from (0,0) down to (50,100) and up to (100,0)
    Then the fitted line has a corner within 2 of (50,100)

  Scenario: A smooth curve has no corner
    When the pen draws a circle of radius 50
    Then the fitted line has no corner

  Scenario: A dot stays a dot
    When the pen taps at (5,5)
    Then the fitted line is a dot at (5,5)

  Scenario: A new setting fits the strokes again
    Given the setting "smoothing" is 0.02
    And the pen drew a line 200 long with a bump of 2 in its middle
    When the setting "smoothing" changes to 0
    Then the fitted line rises at least 1 at the bump

  Scenario: Pressure sets the width
    Given the setting "pressure" is on
    And the setting "width" is 2
    When the pen draws through (0,0) at pressure 0.5 and (10,0) at pressure 1
    Then the stroke is 1 wide at (0,0) and 2 wide at (10,0)

  Scenario: A light touch still draws
    Given the setting "pressure" is on
    And the setting "width" is 2
    When the pen draws through (0,0) at pressure 0 and (10,0) at pressure 0.1
    Then the stroke is 0.7 wide at (0,0) and 0.7 wide at (10,0)

  Scenario: Without pressure the width stays the same
    Given the setting "pressure" is off
    And the setting "width" is 2
    When the pen draws through (0,0) at pressure 0.5 and (10,0) at pressure 1
    Then the stroke is 2 wide at (0,0) and 2 wide at (10,0)

  Scenario: The settings stay after a reload
    Given the setting "smoothing" is 0.05
    When the pad reloads
    Then the setting "smoothing" reads 0.05

  Scenario: A reload starts a blank page
    Given the pen drew through "0,0 10,0 20,0"
    When the pad reloads
    Then the pad has 0 strokes
