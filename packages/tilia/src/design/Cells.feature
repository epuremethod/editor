Feature: Cells

  For an author of the course who fills a table that compares spaces, such
  as which of them are compact and which are connected.

  A drag with Alt over a table selects cells, not text: every cell from the
  cell where the drag starts to the cell under the pointer. The mouse down
  is prevented, so the browser starts no selection of text. Each selected
  cell draws as selected. Backspace clears the selected cells and keeps the
  grid. A table pasted over selected cells fills them from the first of
  them. jsdom lays nothing out, so the editor finds the cell under the
  pointer from the element the pointer is on. A column is counted from 1.

  A host's styles may give a cell a white space that drops spaces, such as
  `nowrap` on a first column. A cell the person may edit keeps every space
  typed in it all the same. A cell the person may only read takes the
  host's white space.

  Background:
    Given a table in a section
      | line                                  |
      | @a ¦= Space ¦= Compact ¦= Connected ¦ |
      | @b ¦ The unit circle ¦ yes ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦ yes ¦       |
      | @d ¦ The Cantor set ¦ ? ¦ ? ¦         |

  Scenario: A drag with Alt down a column selects its cells
    When the person drags with Alt from column 2 of row "b" to column 2 of row "d"
    Then the section reads
      | line                                  |
      | @a ¦= Space ¦= Compact ¦= Connected ¦ |
      | @b ¦ The unit circle ¦« yes ¦ yes ¦   |
      | @c ¦ The real line ¦ no ¦ yes ¦       |
      | @d ¦ The Cantor set ¦ ? »¦ ? ¦        |

  Scenario: The mouse down with Alt in a cell is prevented
    When the person drags with Alt from column 2 of row "b" to column 2 of row "d"
    Then the mouse down was prevented

  Scenario: Selected cells in a column draw as selected
    When the person drags with Alt from column 2 of row "b" to column 2 of row "d"
    Then the cells drawn as selected are "b2, c2, d2"

  Scenario: A drag with Alt across rows and columns draws a rectangle of selected cells
    When the person drags with Alt from column 3 of row "c" to column 2 of row "a"
    Then the cells drawn as selected are "a2, a3, b2, b3, c2, c3"

  Scenario: A press with Alt in one cell selects that cell
    When the person presses with Alt in column 1 of row "c"
    Then the cells drawn as selected are "c1"

  Scenario: Backspace clears the selected cells and keeps the grid
    When the person drags with Alt from column 2 of row "b" to column 3 of row "c"
    And the person presses Backspace
    Then the section reads
      | line                                  |
      | @a ¦= Space ¦= Compact ¦= Connected ¦ |
      | @b ¦ The unit circle ¦ \| ¦  ¦        |
      | @c ¦ The real line ¦  ¦  ¦            |
      | @d ¦ The Cantor set ¦ ? ¦ ? ¦         |

  Scenario: Cleared cells draw as selected no more
    When the person drags with Alt from column 2 of row "b" to column 3 of row "c"
    And the person presses Backspace
    Then no cell draws as selected

  Scenario: A table pasted over selected cells fills them from the first
    When the person drags with Alt from column 2 of row "d" to column 3 of row "d"
    And the person pastes
      | text             |
      | \| yes \| no \|  |
      | \| --- \| --- \| |
    Then the section reads
      | line                                  |
      | @a ¦= Space ¦= Compact ¦= Connected ¦ |
      | @b ¦ The unit circle ¦ yes ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦ yes ¦       |
      | @d ¦ The Cantor set ¦ yes ¦ no\| ¦    |

  Scenario: A cell the person may edit keeps the spaces typed in it
    Then the cell in column 1 of row "b" keeps its spaces

  Scenario: A cell the person may only read takes the host's white space
    Given the person may only read the section
    Then the cell in column 1 of row "b" takes the host's white space
