Feature: Atoms

  For an author of the course who edits its formulas, figures and
  exercises, and for a reader who only reads them.

  The host hands the editor its rules by format, and each atom names its
  format. A rule has two parts. Its data parses and encodes the atom's
  value. Its view draws the atom, and may give an editor and a pane. An
  atom whose format has no rule shows as missing, opens nothing, and is
  saved as it came. An atom whose value its rule refuses shows as invalid,
  opens nothing, and is saved as it came.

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
  it, and the placement object is merged key by key. So a change reaches
  only what reads the part that changed. "The same object" in a scenario
  compares with the object the editor held before the first act.

  The person may edit the section, unless a scenario says they may only
  read it. A section the person may only read cannot be typed in, and
  draws every atom.

  In a section the person may edit, a rule's editor draws where its atom
  draws, in place of the drawing, and it stays drawn. No click opens it.
  What happens inside the editor belongs to its rule. Escape inside it
  leaves the caret after the atom. A row that lands gives the editor the
  atom's new value, and the editor stays where it is.

  A click on an atom in a sentence selects it, and the editor shows the
  selected atom's pane, if its rule has one. A display is a whole block: a
  first click selects it whole and shows no pane. A second click or a
  double click shows its pane, or opens its box when its rule has no pane.
  Enter on a selected display shows no pane: it puts an empty paragraph
  under the display, with the caret in it. A third click, or a click outside the pane, hides the pane, and
  Escape in the pane hides it too. The display stays selected. A selected
  display draws as a selected block, with no highlight of text. A click
  with Shift on a display extends the selection up to and including it. A
  person who may only read the section sees a display's pane on one click.
  In these scenarios the pane draws under its atom. A pane the person may only read changes nothing. The pane's own
  leave, or a mouse down in the text, hides it. An atom whose value is a
  string and whose rule has no pane enters the box on a click. An atom the
  person adds, by a shortcut or from the host's menu, is selected too. An
  atom the person pastes shows no pane. The host in these scenarios owns
  the `:::` block `figure`, whose atom is an image.

  The host gives the image of each row. In these scenarios it reads the
  records of the scenario. A record with its bytes on the device draws the
  image. A record without them draws a placeholder of its size. A record
  still on its way draws a placeholder, or the image the atom drew before.
  An id with no record draws as not available.

  The `latex` rule draws its formula. It has no editor and no pane. The
  `image` rule's pane is its placement widget. The widget floats the image
  left or right, or not at all, and sets its width from a few sizes. It
  replaces the image with a file from the computer: the host keeps the file
  as a new record, and the atom's use `src` becomes that record. The host
  in these scenarios keeps a file as the record with the file's title.

  The `exercise` rule's value is an exercise with a box, such as
  `- [ ] Prove that [0, 1] is compact.` It draws the box and the text. Its
  editor is a checkbox and a field for the text.

  The `theorem` rule's value is the statement of a theorem, one paragraph
  of inline markdown. It draws the statement after "Theorem.", and its
  editor is a block editor. A block editor inside an atom is the atom's:
  the section neither reads its input nor takes its caret.

  # ── Rules ──────────────────────────────────────────────────────────────

  Scenario: An atom whose rule has no pane enters the box on a click
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    When the person clicks atom "a8f1"
    Then the box holds atom "a8f1"
    And no pane is shown

  Scenario: An inline atom whose rule has a pane shows it on a click
    Given a section
      | block | text                                           |
      | a     | The open cover {{f2}} has three intervals.║ |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the records
      | record | title     | description                        | width | height | bytes  |
      | r42    | cover.png | Three open intervals cover [0, 1]. | 800   | 400    | device |
    When the person clicks atom "f2"
    Then the pane of atom "f2" is shown
    And the box is closed

  Scenario: An atom the person adds shows its pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
    When the person embeds image "f9"
    Then the pane of atom "f9" is shown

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
    And no pane is shown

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
    And no pane is shown

  Scenario: An exercise whose value its rule refuses draws as invalid
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                         | uses |
      | e1   | exercise | Prove that [0, 1] is compact. |      |
    Then atom "e1" draws invalid "exercise"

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

  # ── Images ─────────────────────────────────────────────────────────────

  Scenario: An image whose bytes are on the device draws the image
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
    Then atom "f2" draws an image described as "Three open intervals cover [0, 1]."

  Scenario: An image whose bytes are not on the device draws a placeholder of its size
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
    Then atom "f2" draws a placeholder of "800 / 400"

  Scenario: An image whose record is on its way draws a placeholder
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

  Scenario: An image with no record draws as not available
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    Then atom "f2" draws "This image is not available."

  Scenario: An image with no use draws as not available
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses |
      | f2   | image  |       |      |
    Then atom "f2" draws "This image is not available."

  Scenario: An image draws once its bytes arrive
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
    Then atom "f2" draws an image described as "Three open intervals cover [0, 1]."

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
    When the pane of atom "f2" writes its use "src" as "r57"
    Then atom "f2" draws an image described as "Three open intervals cover [0, 1]."

  Scenario: An image that lands from another device draws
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
    Then atom "f2" draws an image described as "Three open intervals cover [0, 1]."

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
    And the typed text is
      | atom | format | value         | uses |
      | a8f1 | latex  | U \subseteq X |      |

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

  # ── Reading only ───────────────────────────────────────────────────────

  Scenario: A section the person may only read cannot be typed in
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    And the person may only read the section
    Then the section is not editable

  Scenario: An exercise the person may only read draws the exercise
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    And the person may only read the section
    Then atom "e1" draws the exercise "Prove that [0, 1] is compact."

  Scenario: A click on an image the person may only read shows its pane read-only
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the person may only read the section
    When the person clicks atom "f2"
    Then the pane of atom "f2" is read-only

  Scenario: Pressing in a pane the person may only read changes nothing
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    And the person may only read the section
    When the person clicks atom "f2"
    And the person presses "left" in the pane of atom "f2"
    Then the placement of atom "f2" is ""

  Scenario: A click on a formula the person may only read opens its box read-only
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    And the person may only read the section
    When the person clicks atom "a8f1"
    Then the box holds "U \in \tau"
    And the box is read-only

  Scenario: The box opens three rows high and 48 columns wide
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    When the person clicks atom "a8f1"
    Then the box is 3 rows by 48 columns

  Scenario: The box grows with the lines of its source
    Given a section
      | block | text                                   |
      | a     | A set {{a8f1}} is open by definition.║ |
    And its atoms
      | atom | format | value      | uses |
      | a8f1 | latex  | U \in \tau |      |
    When the person clicks atom "a8f1"
    And the person edits atom "a8f1" to read the lines
      | text                                                                 |
      | \begin{aligned}                                                      |
      | U \in \tau &\iff \forall x \in U,\ \exists \varepsilon > 0,          |
      | &\quad B(x, \varepsilon) \subseteq U                                 |
      | \end{aligned}                                                        |
    Then the box is 4 rows by 61 columns

  # ── The editor ─────────────────────────────────────────────────────────

  Scenario: An atom whose rule has an editor draws it with no click
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    Then atom "e1" draws its editor in place

  Scenario: Typing in an atom's editor changes its value
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person types "Prove that [0, 1] is closed." in the field of atom "e1"
    Then the typed text is
      | atom | format   | value                              | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is closed. |      |

  Scenario: Escape in an atom's editor leaves the caret after the atom
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person presses "Escape" in the field of atom "e1"
    Then the caret is after atom "e1"

  Scenario: An atom's editor stays drawn after Escape
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person presses "Escape" in the field of atom "e1"
    Then atom "e1" draws its editor in place

  Scenario: An atom's editor stays drawn after a mouse down in the text
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person presses the mouse in the field of atom "e1"
    And the person presses the mouse in block "a"
    Then atom "e1" draws its editor in place

  Scenario: A mouse down inside an atom's editor is not prevented
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person presses the mouse in the field of atom "e1"
    Then the mouse down was not prevented

  Scenario: Backspace at the start of a field in an atom's editor leaves the caret in the text
    Given a section
      | block | text                    |
      | a     | Exercises for the week: |
      | b     | :: {{e1}}║              |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person presses "Backspace" at the start of the field of atom "e1"
    Then the caret is after atom "e1"

  Scenario: A paste inside an atom's editor leaves the blocks alone
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person pastes "Every closed subset of a compact space is compact." in the field of atom "e1"
    Then the blocks are
      | block | text                    |
      | a     | Exercises for the week: |
      | b     | :: {{e1}}               |

  Scenario: An arrow key in an atom's editor leaves the caret in the text
    Given a section
      | block | text                    |
      | a     | Exercises for the week: |
      | b     | :: {{e1}}║              |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person presses "ArrowLeft" in the field of atom "e1"
    Then the caret is after atom "e1"

  Scenario: A landed row gives an atom's editor the new value
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When a row lands
      | block | text                    |
      | a     | Exercises for the week: |
      | b     | :: {{e1}}               |
    And its atoms
      | atom | format   | value                                          | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is closed and bounded. |      |
    Then the field of atom "e1" holds "Prove that [0, 1] is closed and bounded."

  Scenario: A landed row keeps the focus in an atom's editor
    Given a section
      | block | text                     |
      | a     | Exercises for the week:║ |
      | b     | :: {{e1}}                |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    When the person presses the mouse in the field of atom "e1"
    And a row lands
      | block | text                          |
      | a     | Exercises for the first week: |
      | b     | :: {{e1}}                     |
    And its atoms
      | atom | format   | value                               | uses |
      | e1   | exercise | - [ ] Prove that [0, 1] is compact. |      |
    Then the field of atom "e1" has the focus

  # ── A block editor inside an atom ──────────────────────────────────────

  Scenario: Typing in the block editor of a theorem changes its value
    Given a section
      | block | text                   |
      | a     | Theorems of the week:║ |
      | b     | :: {{t1}}              |
    And its atoms
      | atom | format  | value                                              | uses |
      | t1   | theorem | Every closed subset of a compact space is compact. |      |
    When the person types "Every closed subset of a compact Hausdorff space is compact." in the block editor of atom "t1"
    Then the typed text is
      | atom | format  | value                                                        | uses |
      | t1   | theorem | Every closed subset of a compact Hausdorff space is compact. |      |

  Scenario: Typing in the block editor of a theorem leaves the section's caret where it was
    Given a section
      | block | text                   |
      | a     | Theorems of the week:║ |
      | b     | :: {{t1}}              |
    And its atoms
      | atom | format  | value                                              | uses |
      | t1   | theorem | Every closed subset of a compact space is compact. |      |
    When the person types "Every closed subset of a compact Hausdorff space is compact." in the block editor of atom "t1"
    Then the section's caret reads "Theorems of the week:║"

  Scenario: Escape in the block editor of a theorem leaves the caret after the atom
    Given a section
      | block | text                   |
      | a     | Theorems of the week:║ |
      | b     | :: {{t1}}              |
    And its atoms
      | atom | format  | value                                              | uses |
      | t1   | theorem | Every closed subset of a compact space is compact. |      |
    When the person presses "Escape" in the block editor of atom "t1"
    Then the caret is after atom "t1"

  # ── Whole blocks ───────────────────────────────────────────────────────

  Scenario: A first click on a display selects it whole
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    Then block "b" is selected whole

  Scenario: A first click on a display shows no pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    Then no pane is shown

  Scenario: A second click on a display shows its pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" twice
    Then the pane of atom "f2" is shown

  Scenario: A double click on a display shows its pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person double-clicks atom "f2"
    Then the pane of atom "f2" is shown

  Scenario: Enter on a selected display shows no pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    And the person presses Enter
    Then no pane is shown

  Scenario: Enter on a selected display puts the caret in an empty paragraph
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    And the person presses Enter
    Then the section's caret reads "║"

  Scenario: A pasted display shows no pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
    When the person pastes
      | text       |
      | ::: figure |
      | :::        |
    Then no pane is shown

  Scenario: A second click on a display formula opens its box
    Given a section
      | block | text                       |
      | a     | Two sets are always open:║ |
      | b     | :: {{a8f1}}                |
    And its atoms
      | atom | format | value                                              | uses |
      | a8f1 | latex  | \emptyset \in \tau \quad\text{and}\quad X \in \tau |      |
    When the person clicks atom "a8f1" twice
    Then the box holds atom "a8f1"

  Scenario: A third click on a display hides its pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" three times
    Then no pane is shown

  Scenario: A display stays selected after a third click
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" three times
    Then block "b" is selected whole

  Scenario: Escape in the pane of a display hides it
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" twice
    And the person presses Escape in the pane of atom "f2"
    Then no pane is shown

  Scenario: A display stays selected after Escape in its pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" twice
    And the person presses Escape in the pane of atom "f2"
    Then block "b" is selected whole

  Scenario: A selected display draws as a selected block
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    Then block "b" draws as selected

  Scenario: A click with Shift on a display extends the selection through it
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" with Shift
    Then the selection runs from the end of block "a" through block "b"

  Scenario: A drag from a display to the paragraph below selects through the paragraph
    Given a section
      | block | text                                              |
      | a     | An open cover of the unit interval:║              |
      | b     | :: {{f2}}                                         |
      | c     | Every open cover of [0, 1] has a finite subcover. |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person drags from atom "f2" to block "c"
    Then the selection runs from the start of block "b" through block "c"

  Scenario: A drag from a display to the paragraph above selects through the paragraph
    Given a section
      | block | text                                               |
      | a     | An open cover of the unit interval:                |
      | b     | :: {{f2}}                                          |
      | c     | Every open cover of [0, 1] has a finite subcover.║ |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person drags from atom "f2" to block "a"
    Then the selection runs from the end of block "b" through block "a"

  Scenario: A drag from a display opens no pane
    Given a section
      | block | text                                              |
      | a     | An open cover of the unit interval:║              |
      | b     | :: {{f2}}                                         |
      | c     | Every open cover of [0, 1] has a finite subcover. |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2"
    And the person drags from atom "f2" to block "c"
    Then no pane is shown

  # ── The pane ───────────────────────────────────────────────────────────

  Scenario: A pane draws under its atom
    Given a section
      | block | text       |
      | a     | :: {{f2}}║ |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" twice
    Then the floater holds the pane of atom "f2"

  Scenario: Leaving the pane hides it
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" twice
    And the pane of atom "f2" leaves
    Then no pane is shown

  Scenario: Leaving the pane leaves the caret after the atom
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" twice
    And the pane of atom "f2" leaves
    Then the caret is after atom "f2"

  Scenario: A mouse down in the text hides the pane
    Given a section
      | block | text                                 |
      | a     | An open cover of the unit interval:║ |
      | b     | :: {{f2}}                            |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person clicks atom "f2" twice
    And the person presses the mouse in block "a"
    Then no pane is shown

  Scenario: A placement from the pane is typed text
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
    When the pane of atom "f2" changes its placement to "width=50%"
    Then the typed text is
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "50%"} |
    And the port receives nothing

  Scenario: A use from the pane is typed text
    Given a section
      | block | text                                |
      | a     | An open cover of the unit interval: |
      | b     | :: {{f2}}║                          |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the pane of atom "f2" writes its use "src" as "r57"
    Then the typed text is
      | atom | format | value | uses    |
      | f2   | image  |       | src=r57 |
    And the port receives nothing

  # ── The image's placement ──────────────────────────────────────────────

  Scenario: Pressing left floats the image left
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    |
      | f2   | image  |       | src=r42 |
    When the person presses "left" in the pane of atom "f2"
    Then the placement of atom "f2" is "float=left"

  Scenario: Pressing none removes the float
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement                         |
      | f2   | image  |       | src=r42 | {"float": "left", "width": "50%"} |
    When the person presses "none" in the pane of atom "f2"
    Then the placement of atom "f2" is "width=50%"

  Scenario: Pressing a size sets the width
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement         |
      | f2   | image  |       | src=r42 | {"float": "left"} |
    When the person presses "25%" in the pane of atom "f2"
    Then the placement of atom "f2" is "float=left, width=25%"

  Scenario: Pressing auto removes the width
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement        |
      | f2   | image  |       | src=r42 | {"width": "50%"} |
    When the person presses "auto" in the pane of atom "f2"
    Then the placement of atom "f2" is ""

  Scenario: The pane presses the float and the size the image has
    Given a section
      | block | text                                      |
      | a     | :: {{f2}}                                 |
      | b     | Three intervals cover the unit interval.║ |
    And its atoms
      | atom | format | value | uses    | placement                          |
      | f2   | image  |       | src=r42 | {"float": "right", "width": "75%"} |
    When the person clicks atom "f2" twice
    Then the pane of atom "f2" presses "right, 75%"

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
