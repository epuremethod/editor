Feature: A block editor

  For an app that edits short texts in place, such as the todos of a plan
  for the course, and for the person who types them.

  A block editor is the editor over one paragraph of inline markdown. What
  an act does in a block editor is in the operations: a form, an insert and
  a block move change nothing, a paste joins its blocks with a space, and
  `# `, `- ` and `{{…}}` are text. This feature is what the editor tells
  its host.

  The host gives the editor its markdown and receives each edit as the
  whole text written back. A text the person leaves alone is never written
  back. When the host gives a new markdown, the editor shows it, and the
  caret keeps its offset where the text allows.

  Enter gives the host the two halves the split makes, and the editor stays
  as it was: the host decides. Backspace with the caret at the start tells
  the host. Escape and a blur tell the host that the person left.

  The host focuses the editor at its start, at its end, or at an offset.
  The offset counts the text as it shows, without its markup.

  A block editor has no look of its own: the host's styles decide it. Its
  root is the element the host names, `span`, `p`, `li` or `h3`, and a
  `span` when the host names none. It draws its text in a span inside its
  root, and its marks as bare elements.

  A block editor given with a caret, written ║, holds the focus at the
  caret.

  A host may let the person edit a block editor or not. A block editor the
  person may not edit draws its text and its marks and takes no caret, so
  the host can drag its row. The host turns the edit on and off, and the
  same element stays on the page.

  # ── Drawing ────────────────────────────────────────────────────────────

  Scenario: A block editor draws its text in a span and its marks as bare elements
    Given a block editor "Prove that **every** closed subset is _compact_."
    Then the editor draws "<span><span>Prove that <strong>every</strong> closed subset is <em>compact</em>.</span></span>"

  Scenario: A block editor draws as a paragraph when the host names one
    Given a block editor "Prove that **every** closed subset is compact." drawn as "p"
    Then the editor draws "<p><span>Prove that <strong>every</strong> closed subset is compact.</span></p>"

  Scenario: A block editor draws as an item when the host names one
    Given a block editor "Prove that [0, 1] is compact." drawn as "li"
    Then the editor draws "<li><span>Prove that [0, 1] is compact.</span></li>"

  Scenario: A block editor draws as a title when the host names one
    Given a block editor "Compactness" drawn as "h3"
    Then the editor draws "<h3><span>Compactness</span></h3>"

  Scenario: An edit in a block editor drawn as a paragraph gives the host the text
    Given a block editor "Prove that __every__ closed subset║ is compact." drawn as "p"
    When the person types "Prove that every closed subset of a compact space║ is compact."
    Then the host receives "Prove that **every** closed subset of a compact space is compact."

  Scenario: A block editor the person may not edit draws its text and its marks
    Given a block editor "Prove that **every** closed subset is _compact_." that the person may not edit
    Then the editor draws "<span><span>Prove that <strong>every</strong> closed subset is <em>compact</em>.</span></span>"

  Scenario: A block editor the person may not edit takes no caret
    Given a block editor "Prove that every closed subset is compact." that the person may not edit
    Then the editor takes no caret

  Scenario: The host lets the person edit in the same element
    Given a block editor "Prove that every closed subset is compact." that the person may not edit
    When the host lets the person edit
    Then the editor takes a caret
    And the editor is the element it was

  # ── Writing ────────────────────────────────────────────────────────────

  Scenario: A text the person leaves alone is not written back
    Given a block editor "Prove that __every__ closed subset is compact.║"
    When the person leaves the editor
    Then the host receives nothing

  Scenario: An edit gives the host the whole text written back
    Given a block editor "Prove that __every__ closed subset║ is compact."
    When the person types "Prove that every closed subset of a compact space║ is compact."
    Then the host receives "Prove that **every** closed subset of a compact space is compact."

  # ── Enter and Backspace ────────────────────────────────────────────────

  Scenario: Enter gives the host the two halves of the text
    Given a block editor "Prove that **[0, 1]** is compact. ║Deduce that it is closed."
    When the person presses "Enter"
    Then the host receives the halves "Prove that **[0, 1]** is compact." and "Deduce that it is closed."

  Scenario: Enter leaves the editor as it was
    Given a block editor "Prove that [0, 1] is compact. ║Deduce that it is closed."
    When the person presses "Enter"
    Then the host receives nothing

  Scenario: Backspace at the start tells the host
    Given a block editor "║Prove that [0, 1] is compact."
    When the person presses "Backspace"
    Then the host hears a backspace at the start

  Scenario: Backspace inside the text does not tell the host
    Given a block editor "Prove║ that [0, 1] is compact."
    When the person presses "Backspace"
    Then the host hears no backspace at the start

  Scenario: A cut gives the host the text without the selection
    Given a block editor "Every open ball in a metric space is open."
    When the person selects " in a metric space"
    And the person cuts
    Then the host receives "Every open ball is open."

  Scenario: A cut after the host lets the person edit removes the selection
    Given a block editor "Every open ball in a metric space is open." that the person may not edit
    When the host lets the person edit
    And the person selects " in a metric space"
    And the person cuts
    Then the host receives "Every open ball is open."

  # ── Leaving ────────────────────────────────────────────────────────────

  Scenario: Escape tells the host that the person left
    Given a block editor "Prove that [0, 1] is compact.║"
    When the person presses "Escape"
    Then the host hears that the person left

  Scenario: A blur tells the host that the person left
    Given a block editor "Prove that [0, 1] is compact.║"
    When the person leaves the editor
    Then the host hears that the person left

  # ── Focus ──────────────────────────────────────────────────────────────

  Scenario: The host focuses the editor at its end
    Given a block editor "Prove that **every** closed subset is compact."
    When the host focuses the editor at its end
    Then the caret reads "Prove that every closed subset is compact.║"

  Scenario: The host focuses the editor at its start
    Given a block editor "Prove that **every** closed subset is compact."
    When the host focuses the editor at its start
    Then the caret reads "║Prove that every closed subset is compact."

  Scenario: An offset counts the text without its markup
    Given a block editor "Prove that **every** closed subset is compact."
    When the host focuses the editor at offset 16
    Then the caret reads "Prove that every║ closed subset is compact."

  # ── A new markdown from the host ───────────────────────────────────────

  Scenario: A new markdown from the host shows in the editor
    Given a block editor "Prove that [0, 1] is compact.║"
    When the host gives the editor "Prove that **[0, 1]** is compact and closed."
    Then the editor draws "<span><span>Prove that <strong>[0, 1]</strong> is compact and closed.</span></span>"

  Scenario: A new markdown from the host keeps the caret's offset
    Given a block editor "Prove that every║ closed subset is compact."
    When the host gives the editor "Prove that **every** closed subset of a compact space is compact."
    Then the caret reads "Prove that every║ closed subset of a compact space is compact."

  Scenario: A caret past the end of a new markdown goes to its end
    Given a block editor "Prove that every closed subset of a compact space is compact.║"
    When the host gives the editor "Prove that [0, 1] is closed."
    Then the caret reads "Prove that [0, 1] is closed.║"
