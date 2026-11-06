Feature: Live atoms

  For a reader of the course whose section holds formulas and figures.

  The host hands the editor its rules by format, and each atom names its
  format. A rule parses the atom's value, gives a first value, loads the
  live atom, and draws it. An atom whose format has no rule shows as
  missing, opens nothing, and is saved as it came. An atom whose value its
  rule refuses shows as invalid, opens nothing, and is saved as it came.

  The placement is the editor's, the same for every format: a float, left
  or right, a width and a rotation. The editor reads it and hands it to the
  rule. A key it does not know, or a value it cannot read, is ignored when
  the atom draws, and kept as it came.

  An atom holds no row id. The rows it shows are its uses, each under the
  key of the atom's id and the rule's slot: the image of atom `f2` is the
  use `f2.src`. A table writes an atom's uses by slot. A value that starts
  with `{` or `[` is JSON, and any other value is a string.

  The editor holds each atom as one object, with its format, its value,
  its uses and its placement. The object stays the same while its id stays
  in the section. A new value, a new use or a new placement is written into
  it, and the placement object is merged key by key. So a change reaches only what reads the part that changed.
  "The same object" in a scenario compares with the object the editor held
  before the first act.

  The editor holds one live atom for each atom id. The loader runs when
  the live atom is first drawn. It runs again when a value it read changes:
  the atom's value, its use, or the record it loads. It then receives the previous
  live atom, so a new image can keep the old one on screen until it is
  ready. A new placement is not read by the loader, so it runs no loader.

  The `latex` rule has no loader, so its live atom is its value, made
  again when the value changes. The `image` rule's live atom is the image
  model: Loading, Uploading, Downloading, Missing or Ready. The image
  loader in these scenarios reads the records of the scenario. A record
  with its bytes on the device is Ready. A record without them is
  Downloading, with its size. A record still on its way leaves the
  previous value. An id with no record is Missing.

  The `image` rule's editor is its placement widget. It floats the image
  left or right, or not at all, and sets its width from a few sizes. It
  replaces the image with a file from the computer: the host keeps the
  file as a new record, and the atom's use `src` becomes that record. The host
  in these scenarios keeps a file as the record with the file's title.

  The `exercise` rule edits its atom in place. Its value is an exercise
  with a box, such as `- [ ] Prove that [0, 1] is compact.` It draws the box
  and the text. Opened, the drawing turns into its editor: a checkbox and a
  field for the text. What happens inside an atom belongs to its rule.

  # ── Rules ──────────────────────────────────────────────────────────────

  Scenario: A formula's live atom is its value
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    Then the live atoms are
      | atom | live       |
      | a8f1 | U \in \tau |

  Scenario: An atom whose rule has no editor enters the box on a click
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    When the person clicks atom "a8f1"
    Then the box holds atom "a8f1"
    And no editor is open

  Scenario: An atom whose rule has an editor opens it on a click
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    When the person clicks atom "f2"
    Then the editor of atom "f2" is open
    And the box is closed

  Scenario: An atom whose format has no rule shows as missing
    Given a section
      | block | text                     |
      | a     | The proof is in {{q7}}.║ |
    And its atoms
      | atom | format           | value                           | uses |
      | q7   | com.example/quiz | {"question": "Is [0, 1] open?"} |      |
    Then atom "q7" draws missing "com.example/quiz"

  Scenario: An atom whose format has no rule opens nothing on a click
    Given a section
      | block | text                     |
      | a     | The proof is in {{q7}}.║ |
    And its atoms
      | atom | format           | value                           | uses |
      | q7   | com.example/quiz | {"question": "Is [0, 1] open?"} |      |
    When the person clicks atom "q7"
    Then the box is closed
    And no editor is open

  Scenario: An atom whose format has no rule is saved as it came
    Given a section
      | block | text                     |
      | a     | The proof is in {{q7}}.║ |
    And its atoms
      | atom | format           | value                           | uses  | placement        |
      | q7   | com.example/quiz | {"question": "Is [0, 1] open?"} | to=r9 | {"width": "50%"} |
    When the person types "The proof is in {{q7}}, below.║"
    And the section is saved
    Then the port receives atom "q7" as it came

  Scenario: An atom whose value its rule refuses shows as invalid
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value            | uses |
      | a8f1 | latex  | {"tex": "U ∈ τ"} |      |
    Then atom "a8f1" draws invalid "latex"

  Scenario: An atom whose value its rule refuses opens nothing on a click
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value            | uses |
      | a8f1 | latex  | {"tex": "U ∈ τ"} |      |
    When the person clicks atom "a8f1"
    Then the box is closed
    And no editor is open

  Scenario: An atom whose value its rule refuses is saved as it came
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value            | uses |
      | a8f1 | latex  | {"tex": "U ∈ τ"} |      |
    When the person types "A set {{a8f1}} is open by its definition.║"
    And the section is saved
    Then the port receives atom "a8f1" as it came

  Scenario: A placement value the editor cannot read is ignored
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    | placement                       |
      | f2   | image  |       | src=r42 | {"float": "up", "width": "50%"} |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    Then atom "f2" draws an image "50%" wide, described as "Three open intervals cover [0, 1]."

  Scenario: A placement value the editor cannot read is kept on save
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    | placement                       |
      | f2   | image  |       | src=r42 | {"float": "up", "width": "50%"} |
    When the person types "An open cover of the closed unit interval:║"
    And the section is saved
    Then the port receives atom "f2" as it came

  # ── Loading ────────────────────────────────────────────────────────────

  Scenario: An image whose record is on its way shows the first value
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | on way |
    Then the live atoms are
      | atom | live         |
      | f2   | Loading(r42) |

  Scenario: An image with no record is missing
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    Then the live atoms are
      | atom | live         |
      | f2   | Missing(r42) |

  Scenario: An image with no use is missing
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses |
      | f2   | image  |       |      |
    Then the live atoms are
      | atom | live      |
      | f2   | Missing() |

  Scenario: An image whose bytes are on the device is ready
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    Then the live atoms are
      | atom | live                  |
      | f2   | Ready(r42, 800 × 400) |

  Scenario: An image whose bytes are not on the device is downloading with its size
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | remote |
    Then the live atoms are
      | atom | live                        |
      | f2   | Downloading(r42, 800 × 400) |

  Scenario: The live atom follows the record when its bytes arrive
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | remote |
    When the bytes of record "r42" arrive
    Then the live atoms are
      | atom | live                  |
      | f2   | Ready(r42, 800 × 400) |

  # ── When the loader runs ───────────────────────────────────────────────

  Scenario: The loader runs once for each atom
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
      | c     | A finite subcover: {{f3}}            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
      | f3   | image  |       | src=r57 |
    And the records
      | record | title      | description                        | width | height | bytes  |
      | r42    | cover.png  | Three open intervals cover [0, 1]. | 800   | 400    | device |
      | r57    | finite.png | Two of the intervals cover [0, 1]. | 800   | 400    | device |
    When the person types "An open cover of the closed unit interval:║"
    Then the loader was called once for each atom
      | atom |
      | f2   |
      | f3   |

  Scenario: A new placement calls no loader
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    When the person places atom "f2" at "width=50%"
    Then the loader was called once for each atom
      | atom |
      | f2   |

  Scenario: A new use runs the loader with the previous live atom
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title      | description                        | width | height | bytes  |
      | r42    | cover.png  | Three open intervals cover [0, 1]. | 800   | 400    | device |
      | r57    | finite.png | Two of the intervals cover [0, 1]. | 600   | 300    | device |
    When the editor of atom "f2" writes its use "src" as "r57"
    Then the loader has run
      | atom | use | previous              |
      | f2   | r42 | Loading(r42)          |
      | f2   | r57 | Ready(r42, 800 × 400) |
    And the live atoms are
      | atom | live                  |
      | f2   | Ready(r57, 600 × 300) |

  Scenario: A new image on its way keeps the previous image on screen
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title      | description                        | width | height | bytes  |
      | r42    | cover.png  | Three open intervals cover [0, 1]. | 800   | 400    | device |
      | r57    | finite.png | Two of the intervals cover [0, 1]. | 600   | 300    | on way |
    When the editor of atom "f2" writes its use "src" as "r57"
    Then the live atoms are
      | atom | live                  |
      | f2   | Ready(r42, 800 × 400) |
    And atom "f2" draws an image described as "Three open intervals cover [0, 1]."

  Scenario: An atom that leaves the section loses its live atom
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    When a row lands
      | block | text                                |
      | a     | An open cover of the unit interval: |
    Then the live atoms are empty

  Scenario: An atom that lands from another device gets a live atom
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    When a row lands
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}                           |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    Then the live atoms are
      | atom | live                  |
      | f2   | Ready(r42, 800 × 400) |

  # ── What stays the same object ─────────────────────────────────────────

  Scenario: Placing an atom writes into its placement object
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "50%"} |
    When the person places atom "f2" at "width=30%"
    Then atom "f2" is the same object
    And the placement of atom "f2" is the same object
    And the placement of atom "f2" is "width=30%"

  Scenario: Placing an atom removes a key the new placement leaves out
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    | placement                      |
      | f2   | image  |       | src=r42 | {"width": "50%", "rotate": 90} |
    When the person places atom "f2" at "width=50%"
    Then the placement of atom "f2" is the same object
    And the placement of atom "f2" is "width=50%"

  Scenario: Editing a formula writes into the same atom
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    When the person edits atom "a8f1" to read "U \subseteq X"
    Then atom "a8f1" is the same object
    And the live atom of "a8f1" is the same object
    And the live atoms are
      | atom | live          |
      | a8f1 | U \subseteq X |

  Scenario: Typing in a block keeps every atom
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
      | b     | :: {{f2}}                              |
    And its atoms
      | atom | format | value      | uses    | placement        |
      | a8f1 | latex  | U \in \tau |         |                  |
      | f2   | image  |            | src=r42 | {"width": "50%"} |
    When the person types "A set {{a8f1}} is open by its definition.║"
    Then the atoms are the same object
    And atom "a8f1" is the same object
    And atom "f2" is the same object
    And the placement of atom "f2" is the same object
    And the live atoms are the same object
    And the live atom of "a8f1" is the same object

  Scenario: A landed row writes into the same atom
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "50%"} |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    When a row lands
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}                           |
    And its atoms
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "30%"} |
    Then atom "f2" is the same object
    And the placement of atom "f2" is the same object
    And the placement of atom "f2" is "width=30%"
    And the loader was called once for each atom
      | atom |
      | f2   |

  Scenario: A new atom leaves the other atoms as they were
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title      | description                        | width | height | bytes  |
      | r42    | cover.png  | Three open intervals cover [0, 1]. | 800   | 400    | device |
      | r57    | finite.png | Two of the intervals cover [0, 1]. | 600   | 300    | device |
    When a row lands
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}                           |
      | c     | :: {{f3}}                           |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
      | f3   | image  |       | src=r57 |
    Then the atoms are the same object
    And atom "f2" is the same object
    And the live atoms are the same object
    And the loader was called once for each atom
      | atom |
      | f2   |
      | f3   |

  # ── Drawing ────────────────────────────────────────────────────────────

  Scenario: An image draws at the width its placement gives
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "50%"} |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    Then atom "f2" draws an image "50%" wide, described as "Three open intervals cover [0, 1]."

  Scenario: An image on its way draws a placeholder
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | on way |
    Then atom "f2" draws a placeholder

  # ── The rule's editor ──────────────────────────────────────────────────

  Scenario: A placement from the editor is typed text
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    When the editor of atom "f2" changes its placement to "width=50%"
    Then the typed text is
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "50%"} |
    And the port receives nothing

  Scenario: A use from the editor is typed text
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the editor of atom "f2" writes its use "src" as "r57"
    Then the typed text is
      | atom | format | value | uses    |
      | f2   | image  |       | src=r57 |
    And the port receives nothing

  Scenario: Closing the editor leaves the caret after the atom
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    And the editor of atom "f2" closes
    Then no editor is open
    And the caret is after atom "f2"

  # ── The image's placement ──────────────────────────────────────────────

  Scenario: Pressing left floats the image left
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person presses "left" in the editor of atom "f2"
    Then the placement of atom "f2" is "float=left"

  Scenario: Pressing none removes the float
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement                         |
      | f2   | image  |       | src=r42 | {"float": "left", "width": "50%"} |
    When the person presses "none" in the editor of atom "f2"
    Then the placement of atom "f2" is "width=50%"

  Scenario: Pressing a size sets the width
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement         |
      | f2   | image  |       | src=r42 | {"float": "left"} |
    When the person presses "25%" in the editor of atom "f2"
    Then the placement of atom "f2" is "float=left, width=25%"

  Scenario: Pressing auto removes the width
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "50%"} |
    When the person presses "auto" in the editor of atom "f2"
    Then the placement of atom "f2" is ""

  Scenario: The widget presses the float and the size the image has
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement                          |
      | f2   | image  |       | src=r42 | {"float": "right", "width": "75%"} |
    When the person clicks atom "f2"
    Then the editor of atom "f2" presses "right, 75%"

  Scenario: An image floated right draws to the right
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement          |
      | f2   | image  |       | src=r42 | {"float": "right"} |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    Then atom "f2" draws an image floated "right"

  Scenario: Replacing the image writes its use and keeps its placement
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement                         |
      | f2   | image  |       | src=r42 | {"float": "left", "width": "50%"} |
    And the records
      | record | title       | description                      | width | height | bytes  |
      | r57    | cover-2.png | Two open intervals cover [0, 1]. | 800   | 400    | device |
    When the person replaces the image of atom "f2" with the file "cover-2.png"
    Then the typed text is
      | atom | format | value | uses    | placement                         |
      | f2   | image  |       | src=r57 | {"float": "left", "width": "50%"} |

  # ── In place ───────────────────────────────────────────────────────────

  Scenario: An atom whose rule edits in place draws its editor where it draws
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    Then atom "e1" draws its editor in place

  Scenario: An atom open in place draws no floater
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    Then no floater is drawn

  Scenario: An atom open in place draws again when its editor closes
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the editor of atom "e1" closes
    Then atom "e1" draws the exercise "Prove that [0, 1] is compact."

  Scenario: Escape inside an atom open in place closes it
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the person presses "Escape" in the field of atom "e1"
    Then no editor is open

  Scenario: A mouse down in the text closes an atom open in place
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the person presses the mouse in block "a"
    Then no editor is open

  Scenario: A mouse down inside an atom open in place is not prevented
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the person presses the mouse in the field of atom "e1"
    Then the mouse down was not prevented

  Scenario: Typing in an atom open in place changes its value
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the person types "Prove that [0, 1] is closed." in the field of atom "e1"
    Then the typed text is
      | atom | format   | value                            | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is closed. |      |

  Scenario: Backspace at the start of a field in an atom open in place leaves the caret in the text
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the person presses "Backspace" at the start of the field of atom "e1"
    Then the caret is after atom "e1"

  Scenario: A paste inside an atom open in place leaves the blocks alone
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the person pastes "Every closed subset of a compact space is compact." in the field of atom "e1"
    Then the blocks are
      | block | text                    |
      | a     | Exercises for the week: |
      | b     | :: {{e1}}               |

  Scenario: An arrow key in an atom open in place leaves the caret in the text
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                             | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person clicks atom "e1"
    And the person presses "ArrowLeft" in the field of atom "e1"
    Then the caret is after atom "e1"

  Scenario: An atom whose rule edits in a floater still opens it under the atom
    Given a section
      | block | text       |
      | a     | :: {{f2}}║ |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    Then the floater holds the editor of atom "f2"
