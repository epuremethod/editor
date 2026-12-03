Feature: Merging an atom

  For an app author who writes the rule of a format, and for the people
  who edit one section together.

  An atom has three versions: Before, Your edit, and the section as it
  stands. A "—" marks a version that does not hold the atom. An atom
  changed on one side only takes that side, and an atom changed the same
  way on both sides takes that change.

  An atom's value and placement belong together, as radif's compound does.
  When both sides change them, a part that both sides changed goes to its
  own merge. A part that one side changed is taken only when it is the one
  part that differs. So a value changed on one side and a placement changed
  on the other conflict.

  A value that both sides changed goes to the merge of its rule's data. A
  rule with no merge conflicts, and so does a value its rule cannot read.
  The `latex` rule merges word by word: changes to different words both
  stand, and two changes to the same word conflict.

  A placement that both sides changed merges field by field, the same for
  every format. A field that both sides changed differently conflicts. A
  field that one side removes is removed.

  The uses of an atom are entries of their own, keyed by slot. A use that
  one side changed takes that side, whatever the value and the placement
  do. Two different rows for one slot conflict.

  A part that conflicts makes the whole atom conflict. An atom that one
  side removes and the other changes conflicts.

  The conflict view's merge button offers this merge for an atom. Radif
  runs the same rule merges and the same placement merge on a row that
  lands, so the button never merges what radif would not.

  # ── The value ──────────────────────────────────────────────────────────

  Scenario: A formula changed on different words keeps both changes
    Given the versions of atom "e1"
      | version   | format | value                     | uses | placement |
      | before    | latex  | \emptyset \in \tau        |      |           |
      | your edit | latex  | \varnothing \in \tau      |      |           |
      | section   | latex  | \emptyset \in \mathcal{T} |      |           |
    Then atom "e1" merges to
      | format | value                       | uses | placement |
      | latex  | \varnothing \in \mathcal{T} |      |           |

  Scenario: A formula changed on the same word conflicts
    Given the versions of atom "e1"
      | version   | format | value                | uses | placement |
      | before    | latex  | \emptyset \in \tau   |      |           |
      | your edit | latex  | \varnothing \in \tau |      |           |
      | section   | latex  | \{\} \in \tau        |      |           |
    Then atom "e1" conflicts

  Scenario: A formula changed only in Your edit takes Your edit
    Given the versions of atom "e1"
      | version   | format | value                | uses | placement |
      | before    | latex  | \emptyset \in \tau   |      |           |
      | your edit | latex  | \varnothing \in \tau |      |           |
      | section   | latex  | \emptyset \in \tau   |      |           |
    Then atom "e1" merges to
      | format | value                | uses | placement |
      | latex  | \varnothing \in \tau |      |           |

  Scenario: A formula changed the same way on both sides takes that change
    Given the versions of atom "e1"
      | version   | format | value                | uses | placement |
      | before    | latex  | \emptyset \in \tau   |      |           |
      | your edit | latex  | \varnothing \in \tau |      |           |
      | section   | latex  | \varnothing \in \tau |      |           |
    Then atom "e1" merges to
      | format | value                | uses | placement |
      | latex  | \varnothing \in \tau |      |           |

  Scenario: An exercise changed on both sides conflicts because its rule has no merge
    Given the versions of atom "e1"
      | version   | format   | value                               | uses | placement |
      | before    | exercise | - [ ] Prove that [0, 1] is bounded. |      |           |
      | your edit | exercise | - [ ] Prove that [0, 1] is closed.  |      |           |
      | section   | exercise | - [x] Prove that [0, 1] is bounded. |      |           |
    Then atom "e1" conflicts

  Scenario: A formula its rule cannot read conflicts
    Given the versions of atom "e1"
      | version   | format | value                     | uses | placement |
      | before    | latex  | \emptyset \in \tau        |      |           |
      | your edit | latex  | {"tex": "U ∈ τ"}          |      |           |
      | section   | latex  | \emptyset \in \mathcal{T} |      |           |
    Then atom "e1" conflicts

  # ── The placement ──────────────────────────────────────────────────────

  Scenario: Placement fields changed on different sides both stand
    Given the versions of atom "f2"
      | version   | format | value | uses    | placement                          |
      | before    | image  |       | src=r42 | {"width": "50%"}                   |
      | your edit | image  |       | src=r42 | {"width": "50%", "float": "right"} |
      | section   | image  |       | src=r42 | {"width": "30%"}                   |
    Then atom "f2" merges to
      | format | value | uses    | placement                          |
      | image  |       | src=r42 | {"width": "30%", "float": "right"} |

  Scenario: A placement field changed differently on both sides conflicts
    Given the versions of atom "f2"
      | version   | format | value | uses    | placement        |
      | before    | image  |       | src=r42 | {"width": "50%"} |
      | your edit | image  |       | src=r42 | {"width": "30%"} |
      | section   | image  |       | src=r42 | {"width": "70%"} |
    Then atom "f2" conflicts

  Scenario: A placement field one side removes is removed
    Given the versions of atom "f2"
      | version   | format | value | uses    | placement                      |
      | before    | image  |       | src=r42 | {"width": "50%", "rotate": 90} |
      | your edit | image  |       | src=r42 | {"width": "50%"}               |
      | section   | image  |       | src=r42 | {"width": "30%", "rotate": 90} |
    Then atom "f2" merges to
      | format | value | uses    | placement        |
      | image  |       | src=r42 | {"width": "30%"} |

  # ── The uses ───────────────────────────────────────────────────────────

  Scenario: A use changed on one side takes that side
    Given the versions of atom "f2"
      | version   | format | value | uses    | placement        |
      | before    | image  |       | src=r42 | {"width": "50%"} |
      | your edit | image  |       | src=r43 | {"width": "50%"} |
      | section   | image  |       | src=r42 | {"width": "30%"} |
    Then atom "f2" merges to
      | format | value | uses    | placement        |
      | image  |       | src=r43 | {"width": "30%"} |

  Scenario: A use changed to different rows on both sides conflicts
    Given the versions of atom "f2"
      | version   | format | value | uses    | placement        |
      | before    | image  |       | src=r42 | {"width": "50%"} |
      | your edit | image  |       | src=r43 | {"width": "50%"} |
      | section   | image  |       | src=r44 | {"width": "50%"} |
    Then atom "f2" conflicts

  # ── The whole atom ─────────────────────────────────────────────────────

  Scenario: A formula changed in Your edit and placed in the section conflicts
    Given the versions of atom "e1"
      | version   | format | value                | uses | placement          |
      | before    | latex  | \emptyset \in \tau   |      |                    |
      | your edit | latex  | \varnothing \in \tau |      |                    |
      | section   | latex  | \emptyset \in \tau   |      | {"float": "right"} |
    Then atom "e1" conflicts

  Scenario: An atom removed in the section and changed in Your edit conflicts
    Given the versions of atom "e1"
      | version   | format | value                | uses | placement |
      | before    | latex  | \emptyset \in \tau   |      |           |
      | your edit | latex  | \varnothing \in \tau |      |           |
      | section   | —      | —                    | —    | —         |
    Then atom "e1" conflicts

  Scenario: An atom removed in Your edit and left in the section is removed
    Given the versions of atom "e1"
      | version   | format | value              | uses | placement |
      | before    | latex  | \emptyset \in \tau |      |           |
      | your edit | —      | —                  | —    | —         |
      | section   | latex  | \emptyset \in \tau |      |           |
    Then atom "e1" is removed

  # ── The section ────────────────────────────────────────────────────────
  #
  # The default merge of a section merges an atom that both sides changed
  # by its rule. Where the rule answers a conflict, Your edit stays.

  Scenario: The merge of a section keeps both changes of a formula changed on different words
    Given the versions of atom "e1"
      | version   | format | value                     | uses | placement |
      | before    | latex  | \emptyset \in \tau        |      |           |
      | your edit | latex  | \varnothing \in \tau      |      |           |
      | section   | latex  | \emptyset \in \mathcal{T} |      |           |
    Then the merged section holds atom "e1" as
      | format | value                       | uses | placement |
      | latex  | \varnothing \in \mathcal{T} |      |           |

  Scenario: The merge of a section keeps placement fields changed on different sides
    Given the versions of atom "e1"
      | version   | format | value              | uses | placement                         |
      | before    | latex  | \emptyset \in \tau |      |                                   |
      | your edit | latex  | \emptyset \in \tau |      | {"float": "right"}                |
      | section   | latex  | \emptyset \in \tau |      | {"width": "50%"}                  |
    Then the merged section holds atom "e1" as
      | format | value              | uses | placement                         |
      | latex  | \emptyset \in \tau |      | {"float": "right", "width": "50%"} |

  Scenario: The merge of a section keeps Your edit of a formula changed on the same word
    Given the versions of atom "e1"
      | version   | format | value                | uses | placement |
      | before    | latex  | \emptyset \in \tau   |      |           |
      | your edit | latex  | \varnothing \in \tau |      |           |
      | section   | latex  | \{\} \in \tau        |      |           |
    Then the merged section holds atom "e1" as
      | format | value                | uses | placement |
      | latex  | \varnothing \in \tau |      |           |
