Feature: Gestures

  The pad is an infinite surface in every direction. It starts at (0,0),
  and the view and the ink go anywhere, to the left and above too. The view is the
  point of the pad at the top left of the screen, with a zoom. The pen
  writes. One finger circles strokes to select them, moves an ink group, or
  scrolls. A tap selects nothing. Two
  fingers pan and zoom. A touch while the pen writes is my palm: the pad
  ignores it.

  One finger chooses when it leaves the tap zone, and keeps that choice
  until it lifts. While something is selected, any move moves the
  selection. Otherwise a finger on a stroke moves its group and selects
  nothing, and from empty paper a move mostly up or down scrolls, and any
  other move circles. A loop often starts up or down, so a scroll stays a
  loop in waiting near its start: when the finger turns sideways there, the
  view goes back and the finger circles from where it touched.

  An ink group is the strokes that touch or nearly touch, such as a line
  of my proof. Screen points are written (x,y).

  The delete cross sits 32 px beside the point where the loop ended, on the
  side away from the middle of the selection's box. Its middle stays at
  least 24 px inside the pane. The pane is 1000 by 800 px unless a scenario
  says otherwise.

  Background:
    Given a blank pad
    And the pen drew a stroke "a" through "100,100 200,100"

  Scenario: A tap on a stroke selects nothing
    When one finger taps (150,102)
    Then nothing is selected

  Scenario: A drag on a stroke moves the whole ink group
    Given the pen drew a stroke "b" through "205,100 260,100"
    And the pen drew a stroke "c" through "100,400 200,400"
    When one finger drags from (150,100) to (150,150)
    Then the stroke "b" goes through "205,150 260,150"
    And the stroke "c" goes through "100,400 200,400"

  Scenario: A drag on a stroke selects nothing
    When one finger drags from (150,100) to (150,150)
    Then nothing is selected

  Scenario: One finger taps empty space to clear the selection
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger taps (400,400)
    Then nothing is selected

  Scenario: One finger drags a selected stroke
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger drags from (150,100) to (150,150)
    Then the stroke "a" goes through "100,150 200,150"

  Scenario: One finger drags a stroke that is not selected
    When one finger drags from (150,100) to (150,150)
    Then the stroke "a" goes through "100,150 200,150"

  Scenario: Delete removes the selection
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When I delete the selection
    Then the pad has 0 strokes

  Scenario: One finger never draws
    When one finger drags from (300,300) to (400,300)
    Then the pad has 1 stroke

  Scenario: Two fingers pan
    Given the view is at (100,100) with zoom 1
    When two fingers move together by (-50,-20)
    Then the view shows (150,120) at zoom 1

  Scenario: The view goes past (0,0)
    Given the view is at (40,30) with zoom 1
    When two fingers move together by (100,100)
    Then the view shows (-60,-70) at zoom 1

  Scenario: Two fingers zoom around their middle
    When two fingers spread from 100 apart to 200 apart around (0,0)
    Then the view shows (0,0) at zoom 2

  Scenario: Zooming keeps the point under the fingers
    Given the view is at (100,100) with zoom 1
    When two fingers spread from 100 apart to 200 apart around (200,200)
    Then the view shows (200,200) at zoom 2

  Scenario: Zooming out keeps the point under the fingers, past (0,0)
    Given the view is at (10,10) with zoom 2
    When two fingers pinch from 200 apart to 100 apart around (300,300)
    Then the view shows (-140,-140) at zoom 1

  Scenario: Zooming out stops at 10%
    Given the view is at (0,0) with zoom 0.2
    When two fingers pinch from 200 apart to 50 apart around (0,0)
    Then the view shows (0,0) at zoom 0.1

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

  Scenario: One finger circling strokes selects them
    Given the pen drew a stroke "c" through "100,400 200,400"
    And the pen drew a stroke "d" through "500,100 600,100"
    When one finger circles through "50,50 250,50 250,450 50,450 50,60"
    Then the selection is "a c"

  Scenario: A finger circling strokes selects nothing before it lifts
    When one finger circles through "50,50 250,50 250,450 50,450 50,60" without lifting
    Then nothing is selected

  Scenario: A stroke mostly outside the loop is not selected
    Given the pen drew a stroke "e" through "200,250 300,250 400,250 500,250"
    When one finger circles through "50,50 250,50 250,450 50,450 50,60"
    Then the selection is "a"

  Scenario: A loop around nothing selects nothing
    When one finger circles through "300,300 400,300 400,400 300,400 300,310"
    Then nothing is selected

  Scenario: Delete removes every circled stroke
    Given the pen drew a stroke "c" through "100,400 200,400"
    And one finger circled through "50,50 250,50 250,450 50,450 50,60"
    When I delete the selection
    Then the pad has 0 strokes

  Scenario: The delete cross sits beside the end of the loop
    When one finger circles through "250,150 50,150 50,50 250,50 250,140"
    Then the delete cross is at (282,140)

  Scenario: The delete cross sits on the side away from the selection
    When one finger circles through "60,50 250,50 250,150 60,150 60,60"
    Then the delete cross is at (28,60)

  Scenario: The delete cross stays inside the pane
    Given the pane is 300 by 800 px
    When one finger circles through "250,150 50,150 50,50 250,50 250,140"
    Then the delete cross is at (276,140)

  Scenario: The delete cross follows the selection it deletes
    Given one finger circled through "250,150 50,150 50,50 250,50 250,140"
    When one finger drags from (150,100) to (150,150)
    Then the delete cross is at (282,190)

  Scenario: A finger on a stroke of a large ink group moves it at once
    Given the pad holds 2000 more strokes, 400 of them in one ink group at (0,1000)
    When one finger drags from (10,1005) to (10,1055)
    Then the drag took less than 100 ms
    And 400 strokes moved by (0,50)

  Scenario: A finger that starts on a stroke still moves it
    When one finger drags from (150,100) to (150,150)
    Then the stroke "a" goes through "100,150 200,150"

  Scenario: A dragged stroke goes past (0,0)
    When one finger drags from (150,100) to (0,0)
    Then the stroke "a" goes through "-50,0 50,0"

  Scenario: A tap clears the selection, even on a stroke
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger taps (150,102)
    Then nothing is selected

  Scenario: A drag inside the selection's box moves the selection
    Given the pen drew a stroke "c" through "100,400 200,400"
    And one finger circled through "50,50 250,50 250,450 50,450 50,60"
    When one finger drags from (150,250) to (150,300)
    Then the stroke "a" goes through "100,150 200,150"

  Scenario: A drag outside the selection's box moves the selection
    Given the pen drew a stroke "c" through "100,400 200,400"
    And one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger drags from (400,300) to (450,300)
    Then the stroke "a" goes through "150,100 250,100"

  Scenario: A drag on another stroke moves the selection
    Given the pen drew a stroke "c" through "100,400 200,400"
    And one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger drags from (150,400) to (150,450)
    Then the stroke "a" goes through "100,150 200,150"
    And the stroke "c" goes through "100,400 200,400"

  Scenario: A tap then a loop selects again
    Given the pen drew a stroke "c" through "100,400 200,400"
    And one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger taps (400,300)
    And one finger circles through "50,350 250,350 250,450 50,450 50,360"
    Then the selection is "c"

  Scenario: One finger moving up from empty paper scrolls
    When one finger drags from (300,400) to (300,300)
    Then the view shows (0,100) at zoom 1

  Scenario: A scroll does not select
    When one finger drags from (300,400) to (300,300)
    Then nothing is selected

  Scenario: A scroll goes past (0,0)
    Given the view is at (0,50) with zoom 1
    When one finger drags from (300,300) to (300,400)
    Then the view shows (0,-50) at zoom 1

  Scenario: A scroll under a zoom moves in pad units
    Given the view is at (0,0) with zoom 2
    When one finger drags from (300,400) to (300,300)
    Then the view shows (0,50) at zoom 2

  Scenario: One finger scrolls only up and down
    When one finger drags from (300,400) to (320,300)
    Then the view shows (0,100) at zoom 1

  Scenario: A diagonal move does not scroll
    When one finger drags from (300,300) to (360,240)
    Then the view shows (0,0) at zoom 1

  Scenario: A move that starts sideways never scrolls
    When one finger moves through "300,300 400,300 400,100"
    Then the view shows (0,0) at zoom 1

  Scenario: A scroll that turns sideways keeps scrolling
    When one finger moves through "300,400 300,300 500,300"
    Then the view shows (0,100) at zoom 1

  Scenario: A loop that starts downward selects nothing
    When one finger circles through "50,50 50,450 250,450 250,50 60,50"
    Then nothing is selected

  Scenario: A small loop that starts downward selects what it circles
    When one finger circles through "80,60 80,70 80,80 82,90 86,100 92,110 100,118 115,125 150,130 185,125 205,110 215,95 210,75 190,62 150,58 110,58 85,62"
    Then the selection is "a"
    And the view shows (0,0) at zoom 1

  Scenario: A drag up from empty paper with a selection does not scroll
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger drags from (400,400) to (400,300)
    Then the view shows (0,0) at zoom 1

  Scenario: A drag up from empty paper moves the selection
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger drags from (400,400) to (400,300)
    Then the stroke "a" goes through "100,0 200,0"

  Scenario: A quick lift glides on
    When one finger flicks from (300,400) to (300,300) in 100 ms
    And the glide ends
    Then the view has scrolled more than 100

  Scenario: A lift after a rest does not glide
    When one finger flicks from (300,400) to (300,300) in 100 ms and rests 200 ms before the lift
    And the glide ends
    Then the view shows (0,100) at zoom 1

  Scenario: A glide goes past (0,0)
    Given the view is at (0,50) with zoom 1
    When one finger flicks from (300,300) to (300,400) in 100 ms
    And the glide ends
    Then the view's top is above -50

  Scenario: A touch stops the glide
    Given one finger flicked from (300,400) to (300,300) in 100 ms
    When one finger touches (300,300)
    And 1 second passes
    Then the view has not moved since the touch
