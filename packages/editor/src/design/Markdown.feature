Feature: A markdown field

  For an app that keeps a text as markdown, such as the notes of a chapter
  of the course, and for the person who writes them.

  A markdown field is the editor over one markdown text. The host gives
  the text and receives each edit as the whole text written back. In these
  scenarios `\n` is a line break of the text.

  The host receives a text only when it differs from the last text it gave
  or received. So it receives nothing when the field loads, when the caret
  moves, or when it gives back the text it received. A block the person
  leaves alone keeps its bytes: its line breaks, its marker and its indent.

  When the host gives a new text, the field shows it. A block that stays
  keeps the caret.

  A new text merges with what the person typed and the host has not
  received yet. The base is the last text the host gave. A block changed
  on both sides merges by its words, and the person's words stay where
  both sides changed the same ones. A block edited here and removed there
  stays. The host then receives the merged text, when it differs from the
  text it gave.

  The host receives the text once the person pauses. The scenarios pause
  for no time unless they say so.

  A text with no block still takes the caret: a click in the field makes
  an empty paragraph, and the text stays empty until the person types.

  # ── Writing ────────────────────────────────────────────────────────────

  Scenario: An edit gives the host the whole text
    Given a markdown field "# Compactness\n\nA space is compact when every open cover has a finite subcover.\n"
    When the person types " of X" after "every open cover"
    Then the host receives "# Compactness\n\nA space is compact when every open cover of X has a finite subcover.\n"

  Scenario: A field that loads gives the host nothing
    Given a markdown field "# Compactness\n\nThe circle is compact.\n"
    Then the host receives nothing

  Scenario: A caret move gives the host nothing
    Given a markdown field "# Compactness\n\nThe circle is compact.\n"
    When the person clicks after "The circle"
    Then the host receives nothing

  Scenario: A block the person leaves alone keeps its bytes
    Given a markdown field "A space is compact when every open cover\nhas a finite subcover.\n\n\n- The circle is compact,\n  as a closed bounded set.\n- The real line is not.\n"
    When the person types " unit" after "The"
    Then the host receives "A space is compact when every open cover\nhas a finite subcover.\n\n\n- The unit circle is compact,\n  as a closed bounded set.\n- The real line is not.\n"

  Scenario: A second edit gives the host the text again
    Given a markdown field "The circle is compact.\n"
    When the person types " unit" after "The"
    And the person types " and connected" after "compact"
    Then the host receives "The unit circle is compact and connected.\n"
    And the host received 2 texts

  Scenario: Three blank lines between two paragraphs show as two empty paragraphs
    Given a markdown field "The circle is compact.\n\n\n\nThe real line is not.\n"
    When the person types " unit" after "The"
    Then the field shows 2 empty paragraphs
    And the host receives "The unit circle is compact.\n\n\n\nThe real line is not.\n"

  # ── A new text ─────────────────────────────────────────────────────────

  Scenario: A new text from the host shows
    Given a markdown field "The circle is compact.\n"
    When the host gives the field "The circle is compact.\n\nThe real line is not.\n"
    Then the field reads "The circle is compact.The real line is not."
    And the host receives nothing

  Scenario: A new text keeps the caret in a block that stays
    Given a markdown field "The circle is compact.\n\nThe real line is not.\n"
    When the person clicks after "The circle"
    And the host gives the field "The circle is compact.\n\nThe real line is not compact.\n"
    Then the caret reads "The circle║ is compact.The real line is not compact."

  Scenario: The text the host received, given back, moves no caret
    Given a markdown field "The circle is compact.\n"
    When the person types " unit" after "The"
    And the host gives the field "The unit circle is compact.\n"
    Then the caret reads "The unit ║circle is compact."
    And the host received 1 texts

  Scenario: An edit after a new text gives the host the new text with the edit
    Given a markdown field "The circle is compact.\n"
    When the host gives the field "The circle is compact.\n\nThe real line is not.\n"
    And the person types " unit" after "The"
    Then the host receives "The unit circle is compact.\n\nThe real line is not.\n"

  # ── A new text over typed words ────────────────────────────────────────

  Scenario: A typed word and a new text for another block both show
    Given a markdown field "The circle is compact.\n\nThe real line is not.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And the host gives the field "The circle is compact.\n\nThe real line is not compact.\n"
    Then the field reads "The unit circle is compact.The real line is not compact."

  Scenario: The host receives the merged text when the pause ends
    Given a markdown field "The circle is compact.\n\nThe real line is not.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And the host gives the field "The circle is compact.\n\nThe real line is not compact.\n"
    And 300 ms pass
    Then the host receives "The unit circle is compact.\n\nThe real line is not compact.\n"

  Scenario: A typed word and a new text for the same block merge by words
    Given a markdown field "The circle is compact.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And the host gives the field "The circle is compact and connected.\n"
    And 300 ms pass
    Then the host receives "The unit circle is compact and connected.\n"

  Scenario: The person's words stay where the new text changed the same ones
    Given a markdown field "The circle is compact.\n" that pauses 300 ms
    When the person types "non" after "is "
    And the host gives the field "The circle is closed.\n"
    And 300 ms pass
    Then the host receives "The circle is noncompact.\n"

  Scenario: A block the person edited stays when the new text has no such block
    Given a markdown field "The circle is compact.\n\nThe real line is not.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And the host gives the field "The real line is not.\n"
    And 300 ms pass
    Then the host receives "The unit circle is compact.\n\nThe real line is not.\n"

  Scenario: A new text over no typed word gives the host nothing
    Given a markdown field "The circle is compact.\n" that pauses 300 ms
    When the host gives the field "The circle is compact and connected.\n"
    And 300 ms pass
    Then the host receives nothing

  Scenario: A block in another spelling that nobody edited goes when the new text has no such block
    Given a markdown field "An *open* set holds a ball around each of its points.\n\nThe real line is not compact.\n" that pauses 300 ms
    When the host gives the field "The real line is not compact.\n"
    Then the field reads "The real line is not compact."

  Scenario: A block in another spelling that nobody edited goes when the next new text has no such block
    Given a markdown field "The real line is not compact.\n"
    When the host gives the field "An *open* set holds a ball around each of its points.\n\nThe real line is not compact.\n"
    And the host gives the field "The real line is not compact.\n"
    Then the field reads "The real line is not compact."

  Scenario: A block in another spelling takes the new text's change to its marked word
    Given a markdown field "Every *open* ball is open.\n" that pauses 300 ms
    When the host gives the field "Every *closed* ball is closed.\n"
    Then the field reads "Every closed ball is closed."

  Scenario: A block in another spelling that nobody edited keeps its bytes beside a merge
    Given a markdown field "An *open* set holds a ball\naround each of its __points__.\n\nThe circle is compact.\n\nThe real line is not.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And the host gives the field "An *open* set holds a ball\naround each of its __points__.\n\nThe circle is compact.\n\nThe real line is not compact.\n"
    And 300 ms pass
    Then the host receives "An *open* set holds a ball\naround each of its __points__.\n\nThe unit circle is compact.\n\nThe real line is not compact.\n"

  # ── The pause ──────────────────────────────────────────────────────────

  Scenario: The host receives nothing before the pause ends
    Given a markdown field "The circle is compact.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And 299 ms pass
    Then the host receives nothing

  Scenario: The host receives the text when the pause ends
    Given a markdown field "The circle is compact.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And 300 ms pass
    Then the host receives "The unit circle is compact.\n"

  Scenario: Two edits in one pause give the host one text
    Given a markdown field "The circle is compact.\n" that pauses 300 ms
    When the person types " unit" after "The"
    And 200 ms pass
    And the person types " and connected" after "compact"
    And 300 ms pass
    Then the host receives "The unit circle is compact and connected.\n"
    And the host received 1 texts

  # ── No block ───────────────────────────────────────────────────────────

  Scenario: A field the host turns read-only takes no caret
    Given a markdown field "A space is compact when every open cover has a finite subcover.\n"
    When the host turns the edit off
    Then the field takes no caret

  Scenario: A click in a field with no block puts the caret in it
    Given a markdown field ""
    When the person clicks in the field
    Then the caret is in an empty paragraph

  Scenario: A click in a field with no block gives the host nothing
    Given a markdown field ""
    When the person clicks in the field
    Then the host receives nothing

  Scenario: A click in a field of blank lines gives the host nothing
    Given a markdown field "\n\n"
    When the person clicks after ""
    Then the host receives nothing

  Scenario: Text typed in a field with no block gives the host the text
    Given a markdown field ""
    When the person clicks in the field
    And the person types "The circle is compact." after ""
    Then the host receives "The circle is compact.\n"
