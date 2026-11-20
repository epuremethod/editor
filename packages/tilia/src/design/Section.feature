Feature: A section editor

  For a host that draws several sections on one page, such as the pages
  of a course's docs, and for the person who types in them.

  A host may give a section editor a prefix, so that the blocks of two
  editors on one page never share an id in the DOM. The prefix goes before
  each block's id, and the editor reads what is typed through it.

  Chrome puts an end of a selection between two blocks when the pointer is
  beside a table or in the gap above it. An end between blocks is in the
  block on the selection's side: the start of the block after it, or the
  end of the block before it. A click beside a row of a table puts the
  caret at the end of that row. jsdom lays nothing out, so there it is the
  last row.

  An edit that removes the block holding the DOM caret leaves the caret
  between blocks. The editor puts it back in the block the model names, so
  the next letter lands there.

  Scenario: A section editor given a prefix takes what is typed
    Given a section editor with the prefix "s1-"
      | block | text                                   |
      | a     | An open set is a union of open balls.║ |
    When the person types "An open set is a union of open balls in X.║"
    Then block "a" holds "An open set is a union of open balls in X."

  Scenario: A selection from before a table to after it copies the whole table
    Given a section editor
      | block | text                                    |
      | a     | Some spaces are compact.                |
      | h     | ¦= Space ¦= Compact ¦                   |
      | r     | ¦ The circle ¦ yes ¦                    |
      | s     | ¦ The real line ¦ no ¦                  |
      | b     | Compactness is a topological property. |
    When the person selects from before the table to after it
    And the person copies
    Then the copy reads
      | line                 |
      | \| Space \| Compact \| |
      | \| --- \| --- \|       |
      | \| The circle \| yes \| |
      | \| The real line \| no \| |

  Scenario: A selection from after a table to before it runs from its last row to its header
    Given a section editor
      | block | text                                    |
      | a     | Some spaces are compact.                |
      | h     | ¦= Space ¦= Compact ¦                   |
      | r     | ¦ The circle ¦ yes ¦                    |
      | s     | ¦ The real line ¦ no ¦                  |
      | b     | Compactness is a topological property. |
    When the person selects from after the table to before it
    Then the selection runs from the end of block "s" to the start of block "h"

  Scenario: A click right after a table puts the caret at the end of its last row
    Given a section editor
      | block | text                                    |
      | a     | Some spaces are compact.                |
      | h     | ¦= Space ¦= Compact ¦                   |
      | r     | ¦ The circle ¦ yes ¦                    |
      | s     | ¦ The real line ¦ no ¦                  |
      | b     | Compactness is a topological property. |
    When the person clicks right after the table
    Then the caret is at the end of block "s"

  Scenario: Enter after a click right after a table adds a row
    Given a section editor
      | block | text                                    |
      | a     | Some spaces are compact.                |
      | h     | ¦= Space ¦= Compact ¦                   |
      | r     | ¦ The circle ¦ yes ¦                    |
      | s     | ¦ The real line ¦ no ¦                  |
      | b     | Compactness is a topological property. |
    When the person clicks right after the table
    And the person presses Enter
    Then an empty row follows block "s" with the caret in its first cell

  Scenario: Backspace in an empty block puts the caret at the end of the block above
    Given a section editor
      | block | text                     |
      | a     | Every open ball is open. |
      | b     | ║                        |
      | c     | The whole space is open. |
    When the person clicks in block "b"
    And the person presses Backspace
    Then the DOM caret is at the end of block "a"

  Scenario: Brackets and a space put the DOM caret after the box of the new task
    Given a section editor
      | block | text                     |
      | a     | Every open ball is open. |
      | b     | []║                      |
    When the person types "Every open ball is open.[] ║"
    Then the DOM caret is after the box of block "b"
