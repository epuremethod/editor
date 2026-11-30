Feature: Ink

  I write with the pencil. While the pen writes, the line goes exactly
  where the pen goes: a part already drawn never moves. When the pen
  lifts, the stroke is fitted to its size. The fit finds the corners and
  keeps them sharp, then fits smooth curves between them. Every raw point
  stays near the curve: within the tolerance, which is "smoothing" times
  the stroke's diagonal, between 0.3 and 3 pad units. So a small "2" keeps
  its detail, and a large Σ loses its tremor.

  A file keeps the strokes in bands of 2000 pad units, by where they
  start. The table at the start of the file gives each band its place and
  the box of its ink, with the width. So a reader can decompress only the
  bands that meet the view. A reader that does not know the boxes skips
  them.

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

  Scenario: Pressure sets the width
    Given the setting "pressure" is on
    And the setting "width" is 2
    When the pen draws through (0,0) at pressure 0.1 and (10,0) at pressure 0.1503
    Then the stroke is 2 wide at (0,0) and 4 wide at (10,0)

  Scenario: The normal pressure is a setting
    Given the setting "pressure" is on
    And the setting "width" is 2
    And the setting "normal" is 0.05
    When the pen draws through (0,0) at pressure 0.05 and (10,0) at pressure 0.0752
    Then the stroke is 2 wide at (0,0) and 4 wide at (10,0)

  Scenario: A stroke keeps its pressure through a file
    Given the setting "pressure" is on
    And the setting "width" is 2
    When the pen draws through (0,0) at pressure 0.01 and (10,0) at pressure 0.5
    And the strokes are written to a file and read
    Then the stroke paints 0.125 wide at (0,0) and 8 wide at (10,0)

  Scenario: A stroke without pressure keeps one width through a file
    Given the setting "width" is 2
    When the pen draws through (0,0) at pressure 0.01 and (10,0) at pressure 0.5
    And the strokes are written to a file and read
    Then the stroke paints 2 wide at (0,0) and 2 wide at (10,0)

  Scenario: The file gives each band the box of its ink
    Given the setting "width" is 2
    When the pen draws through "100,100 300,200"
    And the strokes are written to a file
    Then the file's band 0 has the box from (99,99) to (301,201)

  Scenario: A band's box holds a stroke that goes down into the next band
    Given the setting "width" is 2
    When the pen draws through "100,100 200,100"
    And the pen draws through "500,1900 500,2600"
    And the strokes are written to a file
    Then the file's band 0 has the box from (99,99) to (501,2601)

  Scenario: A file with no boxes still gives its strokes
    Given a file with no band boxes and a stroke through "100,100 200,100"
    When the file is read
    Then the pad has 1 stroke
    And the file's band 0 has no box

  Scenario: A light touch draws a sixteenth of the width
    Given the setting "pressure" is on
    And the setting "width" is 2
    When the pen draws through (0,0) at pressure 0 and (10,0) at pressure 0.01
    Then the stroke is 0.125 wide at (0,0) and 0.125 wide at (10,0)

  Scenario: A hard press draws four times the width at most
    Given the setting "pressure" is on
    And the setting "width" is 2
    When the pen draws through (0,0) at pressure 0.5 and (10,0) at pressure 1
    Then the stroke is 8 wide at (0,0) and 8 wide at (10,0)

  Scenario: The pressure follows the pen in 120 ms
    When the pen draws through (0,0) at pressure 0.163 at 0 ms and (10,0) at pressure 0.326 at 120 ms
    Then the pressure is 0.266 at (10,0)

  Scenario: The first value of a contact waits for the next one
    When the pen draws through "0,0 5,0 10,0" at pressure "0.08 0.08 0.163", 10 ms apart
    Then the pressure is 0.163 at (0,0)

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
