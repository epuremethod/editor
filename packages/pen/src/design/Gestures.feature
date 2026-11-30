Feature: Gestures

  The pad is an infinite surface in every direction. It starts at (0,0),
  and the view and the ink go anywhere, to the left and above too. The view is the
  point of the pad at the top left of the screen, with a zoom. The pen
  writes. One finger circles strokes to select them, moves the selection,
  or scrolls. A touch never selects a stroke, and a tap selects nothing. Two
  fingers pan and zoom. A touch while the pen writes is my palm: the pad
  ignores it.

  A finger that moves less than 6 px taps. Past 6 px it drags. While
  something is selected, the drag moves the selection. Any other drag, on
  ink or not, is undecided: it records its path and changes nothing. At 20 px
  from where it touched, it chooses, and keeps that choice until it lifts.
  A move mostly up or down scrolls, and the scroll starts from there. Any
  other move circles, and the loop takes the path from where the finger
  touched. A lift before the choice does nothing.

  Screen points are written (x,y).

  Safari on the iPad can stop every touch of a page. The pencil's hover goes
  on, but each lost touch shows as a stop of the hover: a pause of 90 to
  600 ms, after which the hover goes on 2 to 100 px away. Five stops in a
  row, with no contact of the pen between them, say that the touches are
  frozen. The next contact of the pen ends the freeze. A mouse does not
  hover as a pen.

  The delete cross sits on a frame 24 px outside the selection's box. It
  takes the bottom right corner of that frame for a right hand, and the
  bottom left corner for a left hand. Its middle stays at least 24 px
  inside the pane. The pane is 1000 by 800 px unless a
  scenario says otherwise.

  A drag that starts on the top left corner of the frame resizes the
  selection. The frame is 8 px outside the box. The touch must be outside
  the box and at most 24 px from that corner. A touch inside the box
  moves the selection. The bottom right corner of
  the box stays in place. The selection keeps its proportions: the drag
  counts along the diagonal of the box. The width of each stroke follows
  the size, and takes the nearest width of the tray's steps.

  Background:
    Given a blank pad
    And the pen drew a stroke "a" through "100,100 200,100"

  Scenario: A tap on a stroke selects nothing
    When one finger taps (150,102)
    Then nothing is selected

  Scenario: A drag down from a stroke scrolls
    When one finger drags from (150,100) to (150,150)
    Then the view shows (0,-25) at zoom 1
    And the stroke "a" goes through "100,100 200,100"
    And nothing is selected

  Scenario: A loop that starts on a stroke selects what it circles
    When one finger circles through "150,100 250,100 250,150 50,150 50,50 150,50 150,90"
    Then the selection is "a"

  Scenario: One finger taps empty space to clear the selection
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger taps (400,400)
    Then nothing is selected

  Scenario: A tap that clears the selection keeps the tray
    Given the tray is shown
    And one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger taps (400,400)
    Then the tray shows

  Scenario: One finger drags a selected stroke
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger drags from (150,100) to (150,150)
    Then the stroke "a" goes through "100,150 200,150"

  Scenario: A drag from the top left corner shrinks the selection
    Given the pen drew a stroke "b" through "100,200 200,200"
    And one finger circled through "50,50 250,50 250,250 50,250 50,60"
    When one finger drags from (92,92) to (132,132)
    Then the stroke "a" goes through "140,140 200,140"
    And the stroke "b" goes through "140,200 200,200"

  Scenario: A resize keeps the proportions of the selection
    Given the pen drew a stroke "b" through "100,200 200,200"
    And one finger circled through "50,50 250,50 250,250 50,250 50,60"
    When one finger drags from (92,92) to (132,102)
    Then the stroke "a" goes through "125,125 200,125"
    And the stroke "b" goes through "125,200 200,200"

  Scenario: A drag from the top left corner grows the selection
    Given the pen drew a stroke "b" through "100,200 200,200"
    And one finger circled through "50,50 250,50 250,250 50,250 50,60"
    When one finger drags from (92,92) to (42,42)
    Then the stroke "a" goes through "50,50 200,50"
    And the stroke "b" goes through "50,200 200,200"

  Scenario: A resize gives each stroke the nearest width step
    Given the stroke "a" is set to the width 3
    And the pen drew a stroke "b" with the width 8 through "100,200 200,200"
    And one finger circled through "50,50 250,50 250,250 50,250 50,60"
    When one finger drags from (92,92) to (132,132)
    Then the stroke "a" has the width 1.75
    And the stroke "b" has the width 5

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

  Scenario: A contact of the pen with no down draws
    When a contact of the pen moves with pressure through "300,300 350,300 400,300", with no down
    And that contact lifts at (400,300)
    Then the pad has 2 strokes
    And the last stroke keeps the raw points "300,300 350,300 400,300"

  Scenario: A contact with no down ends when its pressure goes
    When a contact of the pen moves with pressure through "300,300 350,300", with no down
    And that contact moves with no pressure to (400,300)
    Then the pad has 2 strokes
    And the last stroke keeps the raw points "300,300 350,300"

  Scenario: A hover of the pen draws nothing
    When a contact of the pen moves with no pressure to (300,300)
    And that contact moves with no pressure to (350,300)
    Then the pad has 1 stroke

  Scenario: A contact with no down ends a stroke whose up never came
    When the pen starts a stroke at (300,300)
    And a contact of the pen moves with pressure through "400,300 450,300", with no down
    And that contact lifts at (450,300)
    Then the pad has 3 strokes
    And the last stroke keeps the raw points "400,300 450,300"

  Scenario: The pen writes again after a cancel
    When the pen starts a stroke at (300,300)
    And Safari cancels the pen at (350,300)
    And a contact of the pen moves with pressure through "400,300 450,300", with no down
    And that contact lifts at (450,300)
    Then the pad has 3 strokes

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

  Scenario: For a right hand the delete cross sits at the bottom right of the box
    When one finger circles through "150,160 50,160 50,40 250,40 250,160 160,160"
    Then the delete cross is at (224,124)

  Scenario: For a left hand the delete cross sits at the bottom left of the box
    Given a left hand
    When one finger circles through "150,160 50,160 50,40 250,40 250,160 160,160"
    Then the delete cross is at (76,124)

  Scenario: The end of the loop does not move the delete cross
    When one finger circles through "60,50 250,50 250,150 60,150 60,60"
    Then the delete cross is at (224,124)

  Scenario: The delete cross stays inside the pane
    Given the pane is 200 by 800 px
    When one finger circles through "250,150 50,150 50,50 250,50 250,140"
    Then the delete cross is at (176,124)

  Scenario: The delete cross follows the selection it deletes
    Given one finger circled through "250,150 50,150 50,50 250,50 250,140"
    When one finger drags from (150,100) to (150,150)
    Then the delete cross is at (224,174)

  Scenario: A finger moves a large selection at once
    Given the pad holds 2000 more strokes, 400 of them in rows at (0,1000)
    And one finger circled through "-10,990 900,990 900,1130 -10,1130 -10,1000"
    When one finger drags from (10,1005) to (10,1055)
    Then the drag took less than 100 ms
    And 400 strokes moved by (0,50)

  Scenario: tilia does not wrap a stroke after a move
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
    When one finger drags from (150,100) to (150,150)
    Then tilia wraps no stroke and no stroke's points

  Scenario: A dragged selection goes past (0,0)
    Given one finger circled through "50,50 250,50 250,150 50,150 50,60"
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
    When one finger moves through "300,400 300,380 300,300"
    Then the view shows (0,80) at zoom 1

  Scenario: A scroll starts where the finger chose
    When one finger moves through "300,400 300,390 300,370 300,300"
    Then the view shows (0,70) at zoom 1

  Scenario: An undecided drag does not scroll
    When one finger moves through "300,400 300,390 300,385"
    Then the view shows (0,0) at zoom 1
    And nothing is selected

  Scenario: A scroll does not select
    When one finger drags from (300,400) to (300,300)
    Then nothing is selected

  Scenario: A scroll goes past (0,0)
    Given the view is at (0,50) with zoom 1
    When one finger moves through "300,300 300,320 300,420"
    Then the view shows (0,-50) at zoom 1

  Scenario: A scroll under a zoom moves in pad units
    Given the view is at (0,0) with zoom 2
    When one finger moves through "300,400 300,380 300,280"
    Then the view shows (0,50) at zoom 2

  Scenario: One finger scrolls only up and down
    When one finger moves through "300,400 300,380 320,280"
    Then the view shows (0,100) at zoom 1

  Scenario: A diagonal move does not scroll
    When one finger drags from (300,300) to (360,240)
    Then the view shows (0,0) at zoom 1

  Scenario: A move that starts sideways never scrolls
    When one finger moves through "300,300 400,300 400,100"
    Then the view shows (0,0) at zoom 1

  Scenario: A scroll that turns sideways keeps scrolling
    When one finger moves through "300,400 300,380 300,300 500,300"
    Then the view shows (0,80) at zoom 1

  Scenario: A swipe down with a wobble where it touched scrolls
    When one finger moves through "400,300 403,306 404,330 404,400 404,500"
    Then nothing is selected
    And the view shows (0,-170) at zoom 1

  Scenario: A swipe down that jogs 20 px sideways after it chose scrolls
    When one finger moves through "400,300 400,310 402,330 420,335 420,460"
    Then nothing is selected
    And the view shows (0,-130) at zoom 1

  Scenario: A loop that starts downward selects nothing
    When one finger circles through "50,50 50,450 250,450 250,50 60,50"
    Then nothing is selected

  Scenario: A loop that starts sideways selects what it circles
    When one finger circles through "60,60 70,62 80,64 150,58 215,95 205,125 150,130 90,120 70,90 62,66"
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
    Then the view shows (0,75) at zoom 1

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

  Scenario: Five stops of the hover freeze the touches
    When the hover of the pen pauses 5 times, each time 200 ms long and 10 px away
    Then the touches are frozen

  Scenario: Four stops of the hover leave the touches free
    When the hover of the pen pauses 4 times, each time 200 ms long and 10 px away
    Then the touches are not frozen

  Scenario: A contact of the pen starts the count again
    When the hover of the pen pauses 3 times, each time 200 ms long and 10 px away
    And the pen draws on the screen through (300,300) and (320,300)
    And the hover of the pen pauses 3 times, each time 200 ms long and 10 px away
    Then the touches are not frozen

  Scenario: A contact of the pen ends the freeze
    Given the hover of the pen paused 5 times, each time 200 ms long and 10 px away
    When the pen draws on the screen through (300,300) and (320,300)
    Then the touches are not frozen

  Scenario: A tap of the pen on the tray ends the freeze
    Given the hover of the pen paused 5 times, each time 200 ms long and 10 px away
    When the pen taps the grip of the tray
    Then the touches are not frozen

  Scenario: A pause longer than 600 ms is no stop
    When the hover of the pen pauses 5 times, each time 700 ms long and 10 px away
    Then the touches are not frozen

  Scenario: A hover with no pause is no stop
    When the pen hovers for 1 second, 3 px every 8 ms
    Then the touches are not frozen

  Scenario: A jump of 100 px is no stop
    When the hover of the pen pauses 5 times, each time 200 ms long and 100 px away
    Then the touches are not frozen

  Scenario: A mouse with no button makes no stop
    When a mouse with no button pauses 5 times, each time 200 ms long and 10 px away
    Then the touches are not frozen
