Feature: Gestures

  The pad is an infinite surface to the right and down. It starts at the
  top left corner, (0,0), and the view never goes past it. The view is the
  point of the pad at the top left of the screen, with a zoom. The pen
  writes. One finger selects an ink group, moves it, or deletes it. Two
  fingers pan and zoom. A touch while the pen writes is my palm: the pad
  ignores it.

  An ink group is the strokes that touch or nearly touch, such as a line
  of my proof. Screen points are written (x,y).

  Background:
    Given a blank pad
    And the pen drew a stroke "a" through "100,100 200,100"

  Scenario: One finger taps a stroke to select it
    When one finger taps (150,102)
    Then the stroke "a" is selected

  Scenario: A tap selects the whole ink group
    Given the pen drew a stroke "b" through "205,100 260,100"
    And the pen drew a stroke "c" through "100,400 200,400"
    When one finger taps (150,102)
    Then the selection is "a b"

  Scenario: One finger taps empty space to clear the selection
    Given one finger tapped (150,102)
    When one finger taps (400,400)
    Then nothing is selected

  Scenario: One finger drags a selected stroke
    Given one finger tapped (150,102)
    When one finger drags from (150,100) to (150,150)
    Then the stroke "a" goes through "100,150 200,150"

  Scenario: One finger drags a stroke that is not selected
    When one finger drags from (150,100) to (150,150)
    Then the stroke "a" goes through "100,150 200,150"
    And the stroke "a" is selected

  Scenario: Delete removes the selection
    Given one finger tapped (150,102)
    When I delete the selection
    Then the pad has 0 strokes

  Scenario: One finger never draws
    When one finger drags from (300,300) to (400,300)
    Then the pad has 1 stroke

  Scenario: Two fingers pan
    Given the view is at (100,100) with zoom 1
    When two fingers move together by (-50,-20)
    Then the view shows (150,120) at zoom 1

  Scenario: The view stops at the top left corner
    Given the view is at (40,30) with zoom 1
    When two fingers move together by (100,100)
    Then the view shows (0,0) at zoom 1

  Scenario: Two fingers zoom around their middle
    When two fingers spread from 100 apart to 200 apart around (0,0)
    Then the view shows (0,0) at zoom 2

  Scenario: Zooming keeps the point under the fingers
    Given the view is at (100,100) with zoom 1
    When two fingers spread from 100 apart to 200 apart around (200,200)
    Then the view shows (200,200) at zoom 2

  Scenario: Zooming out stops at the top left corner
    Given the view is at (10,10) with zoom 2
    When two fingers pinch from 200 apart to 100 apart around (300,300)
    Then the view shows (0,0) at zoom 1

  Scenario: The pen writes in pad units under a zoom
    Given the view is at (100,50) with zoom 2
    When the pen draws on the screen through (0,0) and (20,0)
    Then the last stroke keeps the raw points "100,50 110,50"

  Scenario: A palm touch while the pen writes is ignored
    When the pen starts a stroke at (300,300)
    And one finger taps (500,500)
    And the pen ends the stroke at (400,300)
    Then the pad has 2 strokes
    And nothing is selected

  Scenario: Quick dashes all stay
    When the pen draws 3 dashes in a row, each with a new pointer
    Then the pad has 4 strokes

  Scenario: A new touch of the pen ends the stroke before it
    When the pen starts a stroke at (300,300)
    And the pen touches again at (400,300) before the first stroke's up
    And the pen ends the stroke at (450,300)
    Then the pad has 3 strokes
    And the last stroke keeps the raw points "400,300 450,300"

  Scenario: A late up of the old stroke changes nothing
    When the pen starts a stroke at (300,300)
    And the pen touches again at (400,300) before the first stroke's up
    And the first stroke's up comes now
    And the pen ends the stroke at (450,300)
    Then the pad has 3 strokes
    And the last stroke keeps the raw points "400,300 450,300"

  Scenario: A cancel keeps the stroke
    When the pen starts a stroke at (300,300)
    And Safari cancels the pen at (350,300)
    Then the pad has 2 strokes
