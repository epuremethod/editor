Feature: A horizontal rule

  For the person who parts two topics of a page, such as the open sets
  and the closed sets of a chapter.

  A rule is a block with no text, and the editor draws it as a line. It is
  a whole block: a click selects it, and the person types nothing in it.
  The rules of the keys are the cards of the Rule group on the Operations
  page.

  Scenario: A rule draws as a line
    Given a section editor
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     | ---                          |
      | c     | Every closed ball is closed. |
    Then the block "b" draws a line

  Scenario: A rule holds no text
    Given a section editor
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     | ---                          |
      | c     | Every closed ball is closed. |
    Then the editor reads "Every open ball is open.Every closed ball is closed."

  Scenario: A click on a rule selects it
    Given a section editor
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     | ---                          |
      | c     | Every closed ball is closed. |
    When the person clicks the block "b"
    Then the block "b" is selected

  Scenario: Backspace on a selected rule leaves an empty paragraph
    Given a section editor
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     | ---                          |
      | c     | Every closed ball is closed. |
    When the person clicks the block "b"
    And the person presses Backspace
    Then the editor shows
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     |                              |
      | c     | Every closed ball is closed. |

  Scenario: A letter typed on a selected rule changes nothing
    Given a section editor
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     | ---                          |
      | c     | Every closed ball is closed. |
    When the person clicks the block "b"
    And the person presses the key "X"
    Then the editor shows
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     | ---                          |
      | c     | Every closed ball is closed. |

  Scenario: A person who may only read sees the line
    Given a section editor that the person may only read
      | block | text                         |
      | a     | Every open ball is open.     |
      | b     | ---                          |
      | c     | Every closed ball is closed. |
    Then the block "b" draws a line
