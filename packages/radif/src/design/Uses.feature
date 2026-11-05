Feature: Uses

  For a person who shows figures in a section of the course, and for the
  readers who must reach them.

  A section stores each atom as radif's `Atom`: an id, a value and a
  placement. The value is a format's name and a JSON value. The placement
  is a JSON object in radif's own format `placement`, and is `{}` when the
  atom has no particular placement. An atom holds no row id. The rows the
  atoms show are the section's `uses`, a list of radif's `Use`: each use
  is a key, the atom's id and the rule's slot, such as `f2.src`, and a
  row. Radif names the key `slot`. Radif reaches each use at `read`, so a
  reader of the section reaches the rows it shows.

  The binding writes `uses` from the atoms on each save. A use whose atom
  the section no longer holds is not written. One row may stand under two
  keys, so each atom owns its uses.

  The world is Ben's course, "Open sets", over a real client and a wire
  that each scenario answers. A save is the write the binding makes when
  Ben pauses.

  Background:
    Given Ben's course "Open sets"
    And its images
      | image | title      | description                        | width | height |
      | r42   | cover.png  | Three open intervals cover [0, 1]. | 800   | 400    |
      | r57   | finite.png | Two of the intervals cover [0, 1]. | 600   | 300    |

  Scenario: An atom is stored as its value and its placement
    Given its section "Covers"
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{s1}}                           |
    And its atoms
      | atom | format                 | value                                         | uses | placement        |
      | s1   | com.midasum.muse/score | {"rules": "year2", "lesson": 6, "seed": 4417} |      | {"width": "50%"} |
    When Ben types "An open cover of the closed unit interval:" in block "a"
    And the save goes out
    Then the record's atoms are
      | atom | format                 | value                                         | placement        |
      | s1   | com.midasum.muse/score | {"rules": "year2", "lesson": 6, "seed": 4417} | {"width": "50%"} |

  Scenario: A formula with no placement is stored with an empty one
    Given its section "Covers"
      | block | text                                         |
      | a     | The boundary of the unit interval is a pair: |
      | b     | :: {{m1}}                                    |
    And its atoms
      | atom | format | value    | uses |
      | m1   | latex  | \{0, 1\} |      |
    When Ben types "The boundary of the closed unit interval is a pair:" in block "a"
    And the save goes out
    Then the record's atoms are
      | atom | format | value    | placement |
      | m1   | latex  | \{0, 1\} | {}        |

  Scenario: A save writes the uses of the section's atoms
    Given its section "Covers"
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}                           |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When Ben replaces the image of atom "f2" with "r57"
    And the save goes out
    Then the record's uses are
      | key    | row |
      | f2.src | r57 |

  Scenario: A save drops the uses of an atom the section no longer holds
    Given its section "Covers" stored with a use of no atom
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}                           |
    And its stored atoms
      | atom | format | value |
      | f2   | image  |       |
    And its stored uses
      | key    | row |
      | f2.src | r42 |
      | q9.src | r57 |
    When Ben types "An open cover of the closed unit interval:" in block "a"
    And the save goes out
    Then the record's uses are
      | key    | row |
      | f2.src | r42 |

  Scenario: One row stands under the keys of two atoms
    Given its section "Covers"
      | block | text                   |
      | a     | The same cover, twice: |
      | b     | :: {{f2}}              |
      | c     | :: {{f3}}              |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
      | f3   | image  |       | src=r42 |
    When Ben types "The same cover, drawn twice:" in block "a"
    And the save goes out
    Then the record's uses are
      | key    | row |
      | f2.src | r42 |
      | f3.src | r42 |
