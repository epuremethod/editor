Feature: Width

  The width cell steps through a table of widths, from 0.0625 up to 192. Each
  octave holds four equal steps, so a step grows with the width: 0.125 from
  0.5, 0.25 from 1, 0.5 from 2, and on. The pen moves 9 px for one step, after a
  dead zone of 12 px. Up is wider, and 36 px doubles the width.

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
