Feature: Grip

  For an author of the course who puts the steps of a proof in another
  order, or the rows of a table that compares spaces.

  A grip shows in the margin beside one block. It goes to the block the
  mouse last moved over or beside in the margin, or to the block the caret
  last went to, whichever came last. It never goes back on its own: the mouse leaving the text
  leaves it where it is. Typing hides it until the mouse moves or the caret
  goes to another block. A press on the grip shows a ghost of the block that
  follows the pointer, and the block stays in its place. A line shows
  where it lands, only where a drop changes the document. A click on the
  grip of a row or of a column, with no drag, opens a menu that adds or
  removes a row or a column. The rules of a drop are the cards of the Drop group on
  the Operations page.

  Scenario: The block under the mouse shows a grip
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person moves the mouse over the block "b"
    Then only the block "b" shows a grip

  Scenario: The mouse in the margin beside a block shows its grip
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person moves the mouse over the block "a"
    And the person moves the mouse in the margin beside the block "c"
    Then only the block "c" shows a grip

  Scenario: The mouse on the grip keeps the grip on its block
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person moves the mouse over the block "b"
    And the person moves the mouse over the grip
    Then only the block "b" shows a grip

  Scenario: The grip goes to the block the caret goes to
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person moves the mouse over the block "a"
    And the caret goes to the block "c"
    Then only the block "c" shows a grip

  Scenario: The grip stays where it is when the mouse leaves the text
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person clicks in the block "c"
    And the person moves the mouse over the block "a"
    And the mouse leaves the text
    Then only the block "a" shows a grip

  Scenario: The grip goes to the block the mouse moves over
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person clicks in the block "c"
    And the person moves the mouse over the block "a"
    Then only the block "a" shows a grip

  Scenario: Typing hides the grip
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person clicks in the block "c"
    And the mouse leaves the text
    And the person presses the key "s"
    Then no block shows a grip

  Scenario: A mouse move after typing shows the grip again
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person clicks in the block "c"
    And the person presses the key "s"
    And the person moves the mouse over the block "b"
    Then only the block "b" shows a grip

  Scenario: A press on the grip keeps the block on the page
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person presses the grip of the block "b"
    Then no block is hidden

  Scenario: A press on the grip shows no line
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person presses the grip of the block "b"
    Then no line shows

  Scenario: A press on the grip shows a ghost of the block
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person presses the grip of the block "b"
    Then a ghost shows "Any union of open sets is open."

  Scenario: Letting go where the block is changes nothing
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person presses the grip of the block "b"
    And the person lets go
    Then the editor shows
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |

  Scenario: A drag of the grip draws a line where the block lands
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person drags the grip of the block "c" over the top half of the block "a"
    Then a line shows above the block "a"

  Scenario: A drop puts the block at the line
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person drags the grip of the block "c" over the top half of the block "a"
    And the person lets go
    Then the editor shows
      | block | text                                           |
      | c     | Any finite intersection of open sets is open.  |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |

  Scenario: A drag up the margin lands the block level with the pointer
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person drags the grip of the block "c" up the margin to the top half of the block "a"
    And the person lets go
    Then the editor shows
      | block | text                                           |
      | c     | Any finite intersection of open sets is open.  |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |

  Scenario: Escape during a drag puts the block back
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person drags the grip of the block "c" over the top half of the block "a"
    And the person presses Escape
    And the person lets go
    Then the editor shows
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |

  Scenario: A drag with a finger moves the block
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person drags the grip of the block "c" with a finger over the top half of the block "a"
    And the person lets go
    Then the editor shows
      | block | text                                           |
      | c     | Any finite intersection of open sets is open.  |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |

  Scenario: A row of a table under the mouse shows a grip
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person moves the mouse over the row "c"
    Then only the row "c" shows a grip

  Scenario: The header of a table shows no grip
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person moves the mouse over the row "a"
    Then no block shows a grip

  Scenario: A person who may only read sees no grip
    Given a section editor that the person may only read
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
    When the person moves the mouse over the block "b"
    Then no block shows a grip

  Scenario: A click on a row's grip opens its menu
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks the grip of the row "c"
    Then the menu shows "Add a row above, Add a row below, Remove the row"

  Scenario: Add a row above puts an empty row above with the caret in it
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks the grip of the row "c"
    And the person chooses "Add a row above"
    Then the section reads
      | line                       |
      | ¦= Space ¦= Compact ¦      |
      | ¦ The unit circle ¦ yes ¦  |
      | ¦ \| ¦  ¦                  |
      | ¦ The real line ¦ no ¦     |

  Scenario: Add a row below puts an empty row below with the caret in it
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks the grip of the row "b"
    And the person chooses "Add a row below"
    Then the section reads
      | line                       |
      | ¦= Space ¦= Compact ¦      |
      | ¦ The unit circle ¦ yes ¦  |
      | ¦ \| ¦  ¦                  |
      | ¦ The real line ¦ no ¦     |

  Scenario: Remove the row removes the row
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks the grip of the row "b"
    And the person chooses "Remove the row"
    Then the section reads
      | line                       |
      | ¦= Space ¦= Compact ¦      |
      | ¦ The real line\| ¦ no ¦    |

  Scenario: The column under the mouse shows a grip
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person moves the mouse over column 2 of row "c"
    Then only column 2 shows a grip

  Scenario: A click on a column's grip opens its menu
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person moves the mouse over column 2 of row "c"
    And the person clicks the grip of column 2
    Then the menu shows "Add a column left, Add a column right, Remove the column"

  Scenario: Add a column right puts an empty column right with the caret in the caret's row
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks in column 1 of row "c"
    And the person clicks the grip of column 1
    And the person chooses "Add a column right"
    Then the section reads
      | line                             |
      | ¦= Space ¦=  ¦= Compact ¦        |
      | ¦ The unit circle ¦  ¦ yes ¦     |
      | ¦ The real line ¦ \| ¦ no ¦      |

  Scenario: Remove the column removes the column
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person moves the mouse over column 2 of row "c"
    And the person clicks the grip of column 2
    And the person chooses "Remove the column"
    Then the section reads
      | line                   |
      | ¦= Space ¦             |
      | ¦ The unit circle ¦    |
      | ¦ The real line\| ¦    |

  Scenario: Escape closes the menu
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks the grip of the row "c"
    And the person presses Escape
    Then no menu shows

  Scenario: A click outside closes the menu
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks the grip of the row "c"
    And the person clicks outside the editor
    Then no menu shows

  Scenario: Undo takes back a choice of the menu
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person clicks the grip of the row "b"
    And the person chooses "Remove the row"
    And the person undoes
    Then the section reads
      | line                       |
      | ¦= Space ¦= Compact ¦      |
      | ¦ The unit circle ¦ yes ¦  |
      | ¦ The real line ¦ no ¦     |

  Scenario: A drag of a row's grip opens no menu
    Given a table in a section
      | line                            |
      | @a ¦= Space ¦= Compact ¦        |
      | @b ¦ The unit circle ¦ yes ¦    |
      | @c ¦ The real line ¦ no ¦       |
    When the person drags the grip of the block "c" over the top half of the block "b"
    And the person lets go
    Then no menu shows

  Scenario: A click on the grip of a paragraph opens no menu
    Given a section editor
      | block | text                                           |
      | a     | A topology on X is a collection of open sets.  |
      | b     | Any union of open sets is open.                |
      | c     | Any finite intersection of open sets is open.  |
    When the person clicks the grip of the block "b"
    Then no menu shows
