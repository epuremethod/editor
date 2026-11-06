Feature: Conflicts

  For a person who edits one section of the course while someone else
  edits it too.

  The editor shows the section as it stands, and only the person changes
  it. The host hands the editor the conflicts of the section, oldest
  first. A conflict holds two whole sections: Before, the version the
  person's edit started from, and Your edit. An entry a scenario's table
  does not name is in each version as it is in the section. A "—" marks an
  entry that a version does not hold.

  A conflicted section draws a conflict pill. Clicking the pill shows the
  conflict and changes nothing in the section. Every entry that any of the
  three versions holds takes its place, and an entry whose three versions
  are not all the same shows Before and Your edit above it, side by side
  and smaller. A version that does not hold the entry says "removed". The
  versions can be read and copied, not edited. A version that equals
  another says so, and the entry below says so too.

  A block's version draws as a block. An atom's version draws through the
  rule of its format, with the uses of that version, and never as its
  editor. A use belongs to its atom: when the use `f2.src` differs, atom
  `f2` shows its versions. A click on a version shows its rule's pane, or
  the box, read-only.

  For each entry, the view asks the host's merge for Your edit over the
  section as it stands. Where the merge answers a value, Your edit shows a
  merge button, and a click writes that value into the section. Where it
  answers a conflict, there is no button.

  With more than one conflict, a navigation at the top of the section
  steps from one conflict to the next, and changes every version at once.
  Pressing Done tells the host.

  # ── The pill ───────────────────────────────────────────────────────────

  Scenario: A conflicted section draws a conflict pill
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    Then the section draws a conflict pill

  Scenario: A section with no conflict draws no pill
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    Then the section draws no conflict pill

  Scenario: A conflicted section shows no versions before the pill is clicked
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    Then no entry shows versions

  Scenario: Clicking the pill changes nothing in the section
    Given a section
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.║     |
      | b     | Unions and finite intersections of open sets are open. |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                                        |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X.             |
      | 1        | block | b  | Unions and finite intersections of open sets are open.   | Arbitrary unions and finite intersections of open sets are open. |
    And the host merges
      | conflict | entry | id | merged                                                           |
      | 1        | block | a  | conflict                                                         |
      | 1        | block | b  | Arbitrary unions and finite intersections of open sets are open. |
    When the person clicks the conflict pill
    Then the typed text is empty
    And the port receives nothing

  # ── The versions ───────────────────────────────────────────────────────

  Scenario: Clicking the pill shows versions above each entry that differs
    Given a section
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.║     |
      | b     | The empty set and X are open.                          |
      | c     | Unions and finite intersections of open sets are open. |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                                        |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X.             |
      | 1        | block | b  | The empty set and X are open.                            | The empty set and X are open.                                    |
      | 1        | block | c  | Unions and finite intersections of open sets are open.   | Arbitrary unions and finite intersections of open sets are open. |
    When the person clicks the conflict pill
    Then the entries that show versions are
      | entry | id |
      | block | a  |
      | block | c  |

  Scenario: A block shows Before and Your edit above it
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    When the person clicks the conflict pill
    Then block "a" shows above it
      | version   | text                                                     |
      | Before    | A topology on a set X is a collection τ of subsets of X. |
      | Your edit | A topology on a set X is a family τ of subsets of X.     |

  Scenario: The versions cannot be edited
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    When the person clicks the conflict pill
    Then the versions above block "a" are not editable

  Scenario: An atom draws its versions through its rule, with each version's uses
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r63 |
    And the records
      | record | title      | description                        | width | height | bytes  |
      | r42    | cover.png  | Three open intervals cover [0, 1]. | 800   | 400    | device |
      | r57    | finite.png | Two of the intervals cover [0, 1]. | 800   | 400    | device |
      | r63    | arcs.png   | Four open arcs cover [0, 1].       | 800   | 400    | device |
    And its conflicts
      | conflict | entry | id     | before | your edit |
      | 1        | use   | f2.src | r42    | r57       |
    When the person clicks the conflict pill
    Then atom "f2" shows above it
      | version   | draws an image described as        |
      | Before    | Three open intervals cover [0, 1]. |
      | Your edit | Two of the intervals cover [0, 1]. |

  Scenario: Clicking a formula's version opens its box read-only
    Given a section
      | block | text                                   |
      | a     | The empty set and X are open: {{e1}}.║ |
    And its atoms
      | atom | format | value         | uses |
      | e1   | latex  | \{\} \in \tau |      |
    And its conflicts
      | conflict | entry | id | before             | your edit            |
      | 1        | atom  | e1 | \emptyset \in \tau | \varnothing \in \tau |
    When the person clicks the conflict pill
    And the person clicks the "Your edit" version of atom "e1"
    Then the box holds "\varnothing \in \tau"
    And the box is read-only

  Scenario: An exercise's version draws the exercise
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    And its conflicts
      | conflict | entry | id | before                              | your edit                          |
      | 1        | atom  | e1 | - [ ] Prove that [0, 1] is bounded. | - [ ] Prove that [0, 1] is closed. |
    When the person clicks the conflict pill
    Then the "Your edit" version of atom "e1" draws the exercise "Prove that [0, 1] is closed."

  Scenario: Pressing in a version's pane changes nothing
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r63 |
    And its conflicts
      | conflict | entry | id     | before | your edit |
      | 1        | use   | f2.src | r42    | r57       |
    When the person clicks the conflict pill
    And the person clicks the "Your edit" version of atom "f2"
    And the person presses "left" in the pane of the "Your edit" version of atom "f2"
    Then the "Your edit" version of atom "f2" has an empty placement
    And the port receives nothing

  # ── Removed entries ────────────────────────────────────────────────────

  Scenario: A block only Your edit holds shows at the end where Your edit has it
    Given a section
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.║     |
      | b     | Unions and finite intersections of open sets are open. |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                              |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X.   |
      | 1        | block | b  | Unions and finite intersections of open sets are open.   | Unions and finite intersections of open sets are open. |
      | 1        | block | d  | —                                                        | Every topology on X holds the empty set and X.         |
    When the person clicks the conflict pill
    Then the entries in order are
      | entry | id | section |
      | block | a  | a       |
      | block | b  | b       |
      | block | d  | removed |
    And block "d" shows above it
      | version   | text                                           |
      | Before    | removed                                        |
      | Your edit | Every topology on X holds the empty set and X. |

  Scenario: A block the section no longer holds says it is removed
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                 | your edit                                                        |
      | 1        | block | a  | A topology on a set X is a set τ of subsets of X.      | A topology on a set X is a set τ of subsets of X.                |
      | 1        | block | c  | Unions and finite intersections of open sets are open. | Arbitrary unions and finite intersections of open sets are open. |
    When the person clicks the conflict pill
    Then the entries in order are
      | entry | id | section |
      | block | a  | a       |
      | block | c  | removed |

  # ── Merge ──────────────────────────────────────────────────────────────

  Scenario: An entry the host can merge shows a merge button on Your edit
    Given a section
      | block | text                                                                          |
      | a     | A topology on a set X is a collection τ of subsets of X closed under unions.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    And the host merges
      | conflict | entry | id | merged                                                                   |
      | 1        | block | a  | A topology on a set X is a family τ of subsets of X closed under unions. |
    When the person clicks the conflict pill
    Then the "Your edit" version of block "a" shows a merge button

  Scenario: An entry in conflict shows no merge button
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    And the host merges
      | conflict | entry | id | merged   |
      | 1        | block | a  | conflict |
    When the person clicks the conflict pill
    Then the "Your edit" version of block "a" shows no merge button

  Scenario: Pressing merge writes the merged text into the block
    Given a section
      | block | text                                                                          |
      | a     | A topology on a set X is a collection τ of subsets of X closed under unions.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    And the host merges
      | conflict | entry | id | merged                                                                   |
      | 1        | block | a  | A topology on a set X is a family τ of subsets of X closed under unions. |
    When the person clicks the conflict pill
    And the person presses merge on block "a"
    Then the typed text is
      | block | text                                                                     |
      | a     | A topology on a set X is a family τ of subsets of X closed under unions. |

  Scenario: Pressing merge on a block only Your edit holds puts it in the section
    Given a section
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.║     |
      | b     | Unions and finite intersections of open sets are open. |
    And its conflicts
      | conflict | entry | id | before                                                 | your edit                                              |
      | 1        | block | a  | A topology on a set X is a set τ of subsets of X.      | A topology on a set X is a set τ of subsets of X.      |
      | 1        | block | b  | Unions and finite intersections of open sets are open. | Unions and finite intersections of open sets are open. |
      | 1        | block | d  | —                                                      | Every topology on X holds the empty set and X.         |
    And the host merges
      | conflict | entry | id | merged                                         |
      | 1        | block | d  | Every topology on X holds the empty set and X. |
    When the person clicks the conflict pill
    And the person presses merge on block "d"
    Then the section reads
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | Unions and finite intersections of open sets are open. |
      | d     | Every topology on X holds the empty set and X.         |

  # ── Equal versions ─────────────────────────────────────────────────────

  Scenario: An entry left as it was says it equals "Before"
    Given a section
      | block | text                                                    |
      | a     | Unions and finite intersections of open sets are open.║ |
    And its conflicts
      | conflict | entry | id | before                                                 | your edit                                                        |
      | 1        | block | a  | Unions and finite intersections of open sets are open. | Arbitrary unions and finite intersections of open sets are open. |
    When the person clicks the conflict pill
    Then block "a" says it equals "Before"

  Scenario: An entry that takes Your edit says it equals "Your edit"
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    When the person clicks the conflict pill
    And the person types "A topology on a set X is a family τ of subsets of X.║"
    Then block "a" says it equals "Your edit"

  Scenario: A version the person did not change says it equals "Before"
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                                |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a collection τ of subsets of X. |
    When the person clicks the conflict pill
    Then the version "Your edit" above block "a" says it equals "Before"

  # ── Navigation ─────────────────────────────────────────────────────────

  Scenario: A section with two conflicts shows the first one
    Given a section
      | block | text                                                 |
      | a     | A topology on a set X is a group τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
      | 2        | block | a  | A topology on a set X is a set τ of subsets of X.        | A topology on a set X is a class τ of subsets of X.  |
    When the person clicks the conflict pill
    Then the navigation reads "1 of 2"
    And block "a" shows above it
      | version   | text                                                     |
      | Before    | A topology on a set X is a collection τ of subsets of X. |
      | Your edit | A topology on a set X is a family τ of subsets of X.     |

  Scenario: Next shows the next conflict above every entry
    Given a section
      | block | text                                                   |
      | a     | A topology on a set X is a group τ of subsets of X.║   |
      | b     | Unions and finite intersections of open sets are open. |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                                        |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X.             |
      | 1        | block | b  | Unions and finite intersections of open sets are open.   | Arbitrary unions and finite intersections of open sets are open. |
      | 2        | block | a  | A topology on a set X is a set τ of subsets of X.        | A topology on a set X is a class τ of subsets of X.              |
      | 2        | block | b  | Unions and finite intersections of open sets are open.   | Unions and finite intersections of open sets are open.           |
    When the person clicks the conflict pill
    And the person presses next
    Then the navigation reads "2 of 2"
    And the entries that show versions are
      | entry | id |
      | block | a  |
    And block "a" shows above it
      | version   | text                                                |
      | Before    | A topology on a set X is a set τ of subsets of X.   |
      | Your edit | A topology on a set X is a class τ of subsets of X. |

  # ── Done ───────────────────────────────────────────────────────────────

  Scenario: Pressing Done tells the host
    Given a section
      | block | text                                               |
      | a     | A topology on a set X is a set τ of subsets of X.║ |
    And its conflicts
      | conflict | entry | id | before                                                   | your edit                                            |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    When the person clicks the conflict pill
    And the person presses Done
    Then the host is told the conflicts are done
