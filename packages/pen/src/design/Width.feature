Feature: Width

  The width cell steps through a table of widths, from 0.0625 up to 192. Each
  octave holds four equal steps, so a step grows with the width: 0.125 from
  0.5, 0.25 from 1, 0.5 from 2, and on. The pen moves 9 px for one step, after a
  dead zone of 12 px. Up is wider, and 36 px doubles the width.

  Each lane and each Teacher place keeps the width and the opacity chosen in
  it. The first choice of a lane or a place gives it the current ones. The
  eraser keeps a width of its own, and it starts 12 wide.

  While the pen is in the width cell, its path shows as a line at the width
  and the opacity it is choosing. The lift erases that line.

  Background:
    Given a blank pad

  Scenario: One step up from 1 gives 1.25
    Given I set the width to 1
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 21 px
    Then the width shows 1.25

  Scenario: Four steps up from 1 give 2
    Given I set the width to 1
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 48 px
    Then the width shows 2

  Scenario: One step up from 2 gives 2.5
    Given I set the width to 2
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 21 px
    Then the width shows 2.5

  Scenario: One step up from 8 gives 10
    Given I set the width to 8
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 21 px
    Then the width shows 10

  Scenario: One step up from 16 gives 20
    Given I set the width to 16
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 21 px
    Then the width shows 20

  Scenario: One step down from 1 gives 0.875
    Given I set the width to 1
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves down 21 px
    Then the width shows 0.875

  Scenario: The width stops at 0.0625
    Given I set the width to 0.0625
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves down 48 px
    Then the width shows 0.0625

  Scenario: The width stops at 192
    Given I set the width to 128
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 120 px
    Then the width shows 192

  Scenario: A width between two steps starts from the nearest
    Given I set the width to 3.2
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 21 px
    Then the width shows 3.5

  Scenario: The lift keeps the new width
    Given I set the width to 1
    And the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 48 px
    And the pen lifts
    Then the host heard the width 2

  Scenario: A lane keeps the width chosen in it
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose lane 2
    And the pen moved the width up 48 px
    And the pen chose lane 3
    When the pen chooses lane 2
    Then the width is 2

  Scenario: A lane keeps the opacity chosen in it
    Given the host's color input is "rings"
    And the pen chose lane 2
    And the pen moved the opacity left 87 px
    And the pen chose lane 3
    When the pen chooses lane 2
    Then the opacity is 0.55

  Scenario: A lane chosen for the first time keeps the current width
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose lane 2
    And the pen moved the width up 48 px
    When the pen chooses lane 3
    Then the width is 2

  Scenario: A new width in one lane leaves the other lane's width
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose lane 3
    And the pen chose lane 2
    And the pen moved the width up 48 px
    When the pen chooses lane 3
    Then the width is 1

  Scenario: A stroke takes the width of its lane
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose lane 2
    And the pen moved the width up 48 px
    And the pen chose lane 3
    And the pen chose lane 2
    When the pen draws through "0,0 10,0 20,0"
    Then the last stroke is 2 wide

  Scenario: A Teacher place keeps the width chosen in it
    Given the palette is Teacher
    And I set the width to 1
    And the pen chose place 3 of Teacher
    And the pen moved the width up 48 px
    And the pen chose place 2 of Teacher
    When the pen chooses place 3 of Teacher
    Then the width is 2

  Scenario: A Teacher place keeps the opacity chosen in it
    Given the palette is Teacher
    And the pen chose place 1 of Teacher
    And the pen moved the opacity left 87 px
    And the pen chose place 4 of Teacher
    When the pen chooses place 1 of Teacher
    Then the opacity is 0.55

  Scenario: The eraser keeps a width of its own
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose the eraser
    And the pen moved the width up 48 px
    When the pen chooses lane 2
    Then the width is 1

  Scenario: The width cell opens on the eraser's width
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose the eraser
    And the pen moved the width up 48 px
    And the pen chose lane 2
    And the pen chose the eraser
    When the pen goes into the width cell
    Then the width shows 24

  Scenario: The host hears the width of a lane
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose lane 2
    When the pen moves the width up 48 px
    Then the host heard the width 2 for "lane:2"

  Scenario: A reload keeps the width of each lane
    Given the host's color input is "rings"
    And I set the width to 1
    And the pen chose lane 2
    And the pen moved the width up 48 px
    And the pen chose lane 3
    And the pad was made again from the host's settings
    When the pen chooses lane 2
    Then the width is 2

  Scenario: A wrong saved width reads as none
    Given the host's color input is "rings"
    And the host's settings give "lane:2" the width "wide"
    And I set the width to 1
    When the pen chooses lane 2
    Then the width is 1

  Scenario: The width cell shows the path of the pen
    Given the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 21 px
    And the pen moves up 27 px
    Then the width line passes through 3 points

  Scenario: The lift leaves no stroke from the width line
    Given the pen held still at (300,300)
    And the pen went into the width cell
    When the pen moves up 48 px
    And the pen lifts
    Then the pad has no stroke
