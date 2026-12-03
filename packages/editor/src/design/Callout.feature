Feature: A removable callout

  For a host whose callouts hold remarks that go once they are handled,
  such as the comments an agent leaves on a chapter of the course, and for
  the person who resolves them.

  The host names the kinds of callout that are removable. A removable
  callout draws a × at the end of its head. A click on it, or Enter or
  Space on it, removes the start and every block in the callout as one
  act: the port receives it once, and undo brings it back. The mouse down
  on the × is prevented, so the caret does not move into the head. A
  callout of another kind draws no ×, and a person who may only read sees
  none.

  Background:
    Given a section whose host removes "comment"
      | line                                                               |
      | @a A space is compact when every open cover has a finite subcover. |
      | @b ::: comment "Claude" 2026-11-12                                 |
      | @c Name the cover.                                                 |
      | :::                                                                |
      | @d ::: note "Anna" 2026-11-07                                      |
      | @e Every closed subset of a compact space is compact.              |
      | :::                                                                |

  Scenario: A removable callout draws a × at the end of its head
    Then callout "b" ends its head with
      | html                                                                         |
      | <button type="button" class="callout__remove" aria-label="Remove">×</button> |

  Scenario: A click on the × of a removable callout removes it
    When the person clicks the × of callout "b"
    Then the section holds blocks "a, d, e"

  Scenario: A click on the × sends the section to the port once
    When the person clicks the × of callout "b"
    Then the port receives once the blocks "a, d, e"

  Scenario: The mouse down on the × is prevented
    When the person clicks the × of callout "b"
    Then the mouse down was prevented

  Scenario: Undo after a click on the × brings the callout back
    When the person clicks the × of callout "b"
    And the person undoes
    Then the section holds blocks "a, b, c, d, e"

  Scenario: Enter on the × removes the callout
    When the person presses "Enter" on the × of callout "b"
    Then the section holds blocks "a, d, e"

  Scenario: Space on the × removes the callout
    When the person presses " " on the × of callout "b"
    Then the section holds blocks "a, d, e"

  Scenario: A callout of another kind draws no ×
    Then callout "d" draws no ×

  Scenario: A reader sees no ×
    Given the person may only read the section
    Then callout "b" draws no ×
