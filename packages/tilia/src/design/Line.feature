Feature: A line

  For an app that edits short texts in place, such as the todos of a plan
  for the course, and for the person who types them.

  A line is the editor over one paragraph of inline markdown. What an act
  does in a line is in the operations: a form, an insert and a block move
  change nothing, a paste joins its blocks with a space, and `# `, `- `
  and `{{…}}` are text. This feature is what the line tells its host.

  The host gives the line its markdown and receives each edit as the whole
  line written back. A line the person leaves alone is never written back.
  When the host gives a new markdown, the line shows it, and the caret
  keeps its offset where the text allows.

  Enter gives the host the two halves the split makes, and the line stays
  as it was: the host decides. Backspace with the caret at the start tells
  the host. Escape and a blur tell the host that the person left.

  The host focuses the line at its start, at its end, or at an offset. The
  offset counts the text as it shows, without its markup.

  A line has no look of its own: the host's styles decide it. It draws its
  text in a span inside its root span, and its marks as bare elements.

  A line given with a caret, written ║, holds the focus at the caret.

  # ── Drawing ────────────────────────────────────────────────────────────

  Scenario: A line draws its text in a span and its marks as bare elements
    Given a line "Prove that **every** closed subset is _compact_."
    Then the line draws "<span><span>Prove that <strong>every</strong> closed subset is <em>compact</em>.</span></span>"

  # ── Writing ────────────────────────────────────────────────────────────

  Scenario: A line the person leaves alone is not written back
    Given a line "Prove that __every__ closed subset is compact.║"
    When the person leaves the line
    Then the host receives nothing

  Scenario: An edit gives the host the whole line written back
    Given a line "Prove that __every__ closed subset║ is compact."
    When the person types "Prove that every closed subset of a compact space║ is compact."
    Then the host receives "Prove that **every** closed subset of a compact space is compact."

  # ── Enter and Backspace ────────────────────────────────────────────────

  Scenario: Enter gives the host the two halves of the line
    Given a line "Prove that **[0, 1]** is compact. ║Deduce that it is closed."
    When the person presses "Enter"
    Then the host receives the halves "Prove that **[0, 1]** is compact." and "Deduce that it is closed."

  Scenario: Enter leaves the line as it was
    Given a line "Prove that [0, 1] is compact. ║Deduce that it is closed."
    When the person presses "Enter"
    Then the host receives nothing

  Scenario: Backspace at the start tells the host
    Given a line "║Prove that [0, 1] is compact."
    When the person presses "Backspace"
    Then the host hears a backspace at the start

  Scenario: Backspace inside the line does not tell the host
    Given a line "Prove║ that [0, 1] is compact."
    When the person presses "Backspace"
    Then the host hears no backspace at the start

  # ── Leaving ────────────────────────────────────────────────────────────

  Scenario: Escape tells the host that the person left
    Given a line "Prove that [0, 1] is compact.║"
    When the person presses "Escape"
    Then the host hears that the person left

  Scenario: A blur tells the host that the person left
    Given a line "Prove that [0, 1] is compact.║"
    When the person leaves the line
    Then the host hears that the person left

  # ── Focus ──────────────────────────────────────────────────────────────

  Scenario: The host focuses the line at its end
    Given a line "Prove that **every** closed subset is compact."
    When the host focuses the line at its end
    Then the caret reads "Prove that every closed subset is compact.║"

  Scenario: The host focuses the line at its start
    Given a line "Prove that **every** closed subset is compact."
    When the host focuses the line at its start
    Then the caret reads "║Prove that every closed subset is compact."

  Scenario: An offset counts the text without its markup
    Given a line "Prove that **every** closed subset is compact."
    When the host focuses the line at offset 16
    Then the caret reads "Prove that every║ closed subset is compact."

  # ── A new markdown from the host ───────────────────────────────────────

  Scenario: A new markdown from the host shows in the line
    Given a line "Prove that [0, 1] is compact.║"
    When the host gives the line "Prove that **[0, 1]** is compact and closed."
    Then the line draws "<span><span>Prove that <strong>[0, 1]</strong> is compact and closed.</span></span>"

  Scenario: A new markdown from the host keeps the caret's offset
    Given a line "Prove that every║ closed subset is compact."
    When the host gives the line "Prove that **every** closed subset of a compact space is compact."
    Then the caret reads "Prove that every║ closed subset of a compact space is compact."

  Scenario: A caret past the end of a new markdown goes to its end
    Given a line "Prove that every closed subset of a compact space is compact.║"
    When the host gives the line "Prove that [0, 1] is closed."
    Then the caret reads "Prove that [0, 1] is closed.║"
