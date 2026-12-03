Feature: A marked code span

  For the author of a page who marks a word still to settle, as a proof
  that is not written yet.

  The host's blocks may name a code prefix and a mark, such as `!` and
  `mark`, as minidoc's blocks do. A code span whose text starts with that
  prefix then draws with the class `code--mark`. A word between the prefix
  and the first space names the mark, and adds a class: `!blue` adds
  `code--mark-blue`. The word holds letters, digits and dashes. The prefix,
  the word and the space after them do not show on the page. While the
  caret is in the span, the editor shows them, so the person sees what is
  written. The text keeps its bytes. In these scenarios `\n` is a line
  break of the text.

  Scenario: A code span that starts with the prefix and a space draws marked without them
    Given a markdown field "A closed subset of a compact space is compact: `! proof to write`.\n" that the person may only read
    And blocks that mark a code span that starts with "!" as "mark"
    Then the code span draws "<code class='code--mark'>proof to write</code>"

  Scenario: A code span that starts with the prefix and a letter draws marked without the prefix
    Given a markdown field "Every compact subset of a `!Hausdorff` space is closed.\n" that the person may only read
    And blocks that mark a code span that starts with "!" as "mark"
    Then the code span draws "<code class='code--mark'>Hausdorff</code>"

  Scenario: A word after the prefix names the mark
    Given a markdown field "Every compact subset of a Hausdorff space is closed: `!blue keep this proof`.\n" that the person may only read
    And blocks that mark a code span that starts with "!" as "mark"
    Then the code span draws "<code class='code--mark code--mark-blue'>keep this proof</code>"

  Scenario: A code span whose capture is not a word draws as code
    Given a markdown field "A space is Hausdorff when `x != y` have disjoint open neighbourhoods, as `!= x` says.\n" that the person may only read
    And blocks that mark a code span that starts with "!" as "mark"
    Then the code span "!= x" draws "<code>!= x</code>"

  Scenario: A code span with no prefix draws as code
    Given a markdown field "Every compact subset of a `T_2` space is closed.\n" that the person may only read
    And blocks that mark a code span that starts with "!" as "mark"
    Then the code span draws "<code>T_2</code>"

  Scenario: A code span draws as code when no blocks name its prefix
    Given a markdown field "A closed subset of a compact space is compact: `! proof to write`.\n" that the person may only read
    Then the code span draws "<code>! proof to write</code>"

  Scenario: The caret in a marked code span shows its prefix
    Given a markdown field "A closed subset of a compact space is compact: `! proof to write`.\n"
    And blocks that mark a code span that starts with "!" as "mark"
    When the person clicks after "proof"
    Then the code span shows "! proof to write"

  Scenario: The caret in a named mark shows its word
    Given a markdown field "Every compact subset of a Hausdorff space is closed: `!blue keep this proof`.\n"
    And blocks that mark a code span that starts with "!" as "mark"
    When the person clicks after "keep"
    Then the code span shows "!blue keep this proof"

  Scenario: The caret that leaves a marked code span hides its prefix
    Given a markdown field "A closed subset of a compact space is compact: `! proof to write`.\n"
    And blocks that mark a code span that starts with "!" as "mark"
    When the person clicks after "proof"
    And the person clicks after "closed"
    Then the code span shows "proof to write"

  Scenario: A word typed in a marked code span keeps its prefix in the text
    Given a markdown field "A closed subset of a compact space is compact: `! proof to write`.\n"
    And blocks that mark a code span that starts with "!" as "mark"
    When the person types " by Heine-Borel" after "write"
    Then the host receives "A closed subset of a compact space is compact: `! proof to write by Heine-Borel`.\n"
