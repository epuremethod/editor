Feature: Conflicts

  For a person who edits one section of the course while someone else
  edits it too.

  Radif merges a row that lands over a local edit. When the merge names a
  conflict, the record takes the remote row, and radif keeps the person's
  whole edit on the device with its base (radif's rule D19). A later
  conflict on the same record is kept after the first.

  The binding shows the record as it stands. For each kept conflict,
  oldest first, it gives the editor two versions of every entry: Before,
  from the conflict's base, and Your edit, from its local edit. The person
  copies and edits in the section, which saves as always. A save does not
  end a conflict. Done ends every conflict of the section.

  The binding gives radif a merge for each format whose rule has one, and
  the editor's merge of the placement. So a formula that both sides
  changed on different words, or a placement that both sides changed in
  different fields, merges without a conflict. An atom whose value one
  side changed and whose placement the other side changed conflicts whole:
  that is radif's rule for a compound. A merge button on a block writes
  radif's word merge, and on an atom it writes the editor's merge of the
  atom, through the same rules. So a button never merges what radif would
  not.

  How words merge is radif's, and radif's own scenarios cover it. How an
  atom merges part by part is the editor's, and its own scenarios cover it.

  The world is Ben's course, "Open sets", over a real client and a wire
  that each scenario answers. Aisha edits the same section on another
  device, and her row lands by a pull.

  Background:
    Given Ben's course "Open sets"
    And its section "Topologies"
      | block | text                                                     |
      | a     | A topology on a set X is a collection τ of subsets of X. |
      | b     | The empty set and X are open: {{e1}}.                    |
      | c     | Unions and finite intersections of open sets are open.   |
    And its atoms
      | atom | format | value              | uses |
      | e1   | latex  | \emptyset \in \tau |      |
    And Ben is offline
    And Ben saves blocks
      | block | text                                                             |
      | a     | A topology on a set X is a family τ of subsets of X.             |
      | c     | Arbitrary unions and finite intersections of open sets are open. |

  # ── A conflict ─────────────────────────────────────────────────────────

  Scenario: A conflict radif keeps makes the section conflicted
    When a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    Then the section is conflicted

  Scenario: A conflicted section shows the row that landed
    When a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    Then the editor shows
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |

  # ── An atom that merges ────────────────────────────────────────────────

  Scenario: A formula changed on different words on both sides merges
    Given Ben edits atom "e1" to read "\varnothing \in \tau"
    When a row from Aisha lands
      | block | text                                                     |
      | a     | A topology on a set X is a collection τ of subsets of X. |
      | b     | The empty set and X are open: {{e1}}.                    |
      | c     | Unions and finite intersections of open sets are open.   |
    And its atoms
      | atom | format | value                     | uses |
      | e1   | latex  | \emptyset \in \mathcal{T} |      |
    Then the section is not conflicted
    And the editor's atom "e1" reads "\varnothing \in \mathcal{T}"

  Scenario: A placement changed in different fields on both sides merges
    Given Ben places atom "e1" at "float=right"
    When a row from Aisha lands
      | block | text                                                     |
      | a     | A topology on a set X is a collection τ of subsets of X. |
      | b     | The empty set and X are open: {{e1}}.                    |
      | c     | Unions and finite intersections of open sets are open.   |
    And its atoms
      | atom | format | value              | uses | placement        |
      | e1   | latex  | \emptyset \in \tau |      | {"width": "50%"} |
    Then the section is not conflicted
    And the editor's atom "e1" is placed at "float=right, width=50%"

  Scenario: A placement field changed differently on both sides conflicts
    Given Ben places atom "e1" at "float=right"
    When a row from Aisha lands
      | block | text                                                     |
      | a     | A topology on a set X is a collection τ of subsets of X. |
      | b     | The empty set and X are open: {{e1}}.                    |
      | c     | Unions and finite intersections of open sets are open.   |
    And its atoms
      | atom | format | value              | uses | placement         |
      | e1   | latex  | \emptyset \in \tau |      | {"float": "left"} |
    Then the section is conflicted

  Scenario: A formula changed on one side and placed on the other conflicts
    Given Ben edits atom "e1" to read "\varnothing \in \tau"
    When a row from Aisha lands
      | block | text                                                     |
      | a     | A topology on a set X is a collection τ of subsets of X. |
      | b     | The empty set and X are open: {{e1}}.                    |
      | c     | Unions and finite intersections of open sets are open.   |
    And its atoms
      | atom | format | value              | uses | placement          |
      | e1   | latex  | \emptyset \in \tau |      | {"float": "right"} |
    Then the section is conflicted

  # ── The versions ───────────────────────────────────────────────────────

  Scenario: A conflict gives Before and Your edit for each block
    When a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    Then the editor's conflicts are
      | conflict | entry | id | before                                                   | your edit                                                        |
      | 1        | block | a  | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X.             |
      | 1        | block | b  | The empty set and X are open: {{e1}}.                    | The empty set and X are open: {{e1}}.                            |
      | 1        | block | c  | Unions and finite intersections of open sets are open.   | Arbitrary unions and finite intersections of open sets are open. |
      | 1        | atom  | e1 | \emptyset \in \tau                                       | \emptyset \in \tau                                               |

  Scenario: A conflict gives Before and Your edit for an atom
    Given Ben edits atom "e1" to read "\varnothing \in \tau"
    When a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    And its atoms
      | atom | format | value         | uses |
      | e1   | latex  | \{\} \in \tau |      |
    Then the editor's conflicts on atom "e1" are
      | conflict | before             | your edit            |
      | 1        | \emptyset \in \tau | \varnothing \in \tau |

  Scenario: A second conflict is given after the first
    Given a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    And Ben saves blocks
      | block | text                                                |
      | a     | A topology on a set X is a class τ of subsets of X. |
    When a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a group τ of subsets of X.    |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    Then the editor's conflicts on block "a" are
      | conflict | before                                                   | your edit                                            |
      | 1        | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
      | 2        | A topology on a set X is a set τ of subsets of X.        | A topology on a set X is a class τ of subsets of X.  |

  Scenario: Text typed before a row lands is Your edit
    Given Ben types in block "a" "A topology on a set X is a family σ of subsets of X."
    When a row from Aisha lands before the save
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    Then the editor's conflicts on block "a" are
      | conflict | before                                                   | your edit                                            |
      | 1        | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
      | 2        | A topology on a set X is a family τ of subsets of X.     | A topology on a set X is a family σ of subsets of X. |

  Scenario: Pressing merge writes radif's word merge into the section
    Given a row from Aisha lands
      | block | text                                                                         |
      | a     | A topology on a set X is a collection τ of subsets of X closed under unions. |
      | b     | The empty set and X are open: {{e1}}.                                        |
      | c     | Countable unions and finite intersections of open sets are open.             |
    When Ben presses merge on block "a"
    Then the editor shows
      | block | text                                                                     |
      | a     | A topology on a set X is a family τ of subsets of X closed under unions. |
      | b     | The empty set and X are open: {{e1}}.                                    |
      | c     | Countable unions and finite intersections of open sets are open.         |

  Scenario: Pressing merge on an atom writes its rule's merge into the section
    Given Ben edits atom "e1" to read "\varnothing \in \tau"
    And a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    And its atoms
      | atom | format | value                     | uses |
      | e1   | latex  | \emptyset \in \mathcal{T} |      |
    When Ben presses merge on atom "e1"
    Then the editor's atom "e1" reads "\varnothing \in \mathcal{T}"

  # ── Done ───────────────────────────────────────────────────────────────

  Scenario: A save keeps the conflict
    Given a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    When Ben saves blocks
      | block | text                                                             |
      | c     | Arbitrary unions and finite intersections of open sets are open. |
    Then the section is conflicted

  Scenario: Done leaves no conflict after a reopen
    Given a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    And Ben presses Done
    When Ben opens the course again
    Then the section is not conflicted

  # ── Closing ────────────────────────────────────────────────────────────

  Scenario: A closed section does not show a row that lands
    When Ben closes the section
    And a row from Aisha lands
      | block | text                                                   |
      | a     | A topology on a set X is a set τ of subsets of X.      |
      | b     | The empty set and X are open: {{e1}}.                  |
      | c     | Unions and finite intersections of open sets are open. |
    Then the editor shows
      | block | text                                                             |
      | a     | A topology on a set X is a family τ of subsets of X.             |
      | b     | The empty set and X are open: {{e1}}.                            |
      | c     | Arbitrary unions and finite intersections of open sets are open. |
