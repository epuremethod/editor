Feature: A section editor that syncs

  For an app that keeps a section on a server that other devices write to,
  such as a section of the course two people edit, and for the people who
  type in it.

  The host gives the section as it stands on the server, with a version: a
  token of the host's own that says which section this is. It receives each
  update as the whole section, with the version the text was typed over.
  That version is the one that stood when the first unsaved change was
  made. The host passes no merge.

  Typed text reaches the host one second after the first unsaved change,
  or after the pause the host names. An act that changes the list of
  blocks, such as a split, reaches the host at once, with the typed text.
  The host can ask for the typed text at once, and closing the editor
  writes it.

  A section given with a new version lands: the editor merges it with what
  the person typed, and shows the result. The same version given again
  changes nothing. The merge is the editor's own. A block changed on both
  sides merges by its words, and Your words stay where both sides changed
  the same ones. A block edited here and removed there stays. A host may
  give its own merge of a text.

  A landing keeps the caret after the same letter, and waits for a
  composition to end.

  The host gives the conflicts it keeps, each as the section before the
  edit and the edit. The merge button offers the editor's own merge of an
  entry.

  # ── Saving ─────────────────────────────────────────────────────────────

  Scenario: Typed text does not reach the host before the pause ends
    Given a section editor at version "r1"
      | block | text                                 |
      | a     | A set is closed.                     |
      | b     | Both the empty set and X are closed. |
    When the person types " in X" after "A set is closed"
    And 999 ms pass
    Then the host receives nothing

  Scenario: Typed text reaches the host as the whole section when the pause ends
    Given a section editor at version "r1"
      | block | text                                 |
      | a     | A set is closed.                     |
      | b     | Both the empty set and X are closed. |
    When the person types " in X" after "A set is closed"
    And 1000 ms pass
    Then the host receives over version "r1"
      | block | text                                 |
      | a     | A set is closed in X.                |
      | b     | Both the empty set and X are closed. |

  Scenario: Text typed during the pause goes with the same update
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the person types " in X" after "A set is closed"
    And 600 ms pass
    And the person types "sub" after "A "
    And 400 ms pass
    Then the host receives over version "r1"
      | block | text                     |
      | a     | A subset is closed in X. |
    And the host received 1 updates

  Scenario: The host names its own pause
    Given a section editor at version "r1" that pauses 200 ms
      | block | text             |
      | a     | A set is closed. |
    When the person types " in X" after "A set is closed"
    And 200 ms pass
    Then the host receives over version "r1"
      | block | text                  |
      | a     | A set is closed in X. |

  Scenario: A split reaches the host at once with the typed text
    Given a section editor at version "r1"
      | block | text                                           |
      | a     | A set is closed. Both the empty set and X are. |
    When the person types " in X" after "A set is closed"
    And the person clicks after "A set is closed in X."
    And the person presses Enter
    Then the host received 1 updates
    And the host receives over version "r1" the texts
      | text                           |
      | A set is closed in X.          |
      |  Both the empty set and X are. |

  Scenario: An update leaves nothing for the pause to send
    Given a section editor at version "r1"
      | block | text                                           |
      | a     | A set is closed. Both the empty set and X are. |
    When the person types " in X" after "A set is closed"
    And the person clicks after "A set is closed in X."
    And the person presses Enter
    And 1000 ms pass
    Then the host received 1 updates

  Scenario: The host asks for the typed text at once
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the person types " in X" after "A set is closed"
    And the host flushes the editor
    Then the host receives over version "r1"
      | block | text                  |
      | a     | A set is closed in X. |

  Scenario: A flush with no typed text gives the host nothing
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the host flushes the editor
    Then the host receives nothing

  Scenario: Closing the editor writes the typed text
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the person types " in X" after "A set is closed"
    And the host closes the editor
    Then the host receives over version "r1"
      | block | text                  |
      | a     | A set is closed in X. |

  # ── The version ────────────────────────────────────────────────────────

  Scenario: An update names the version that stood at the first unsaved change
    Given a section editor at version "r1"
      | block | text                                 |
      | a     | A set is closed.                     |
      | b     | Both the empty set and X are closed. |
    When the person types " in X" after "A set is closed"
    And the host gives version "r2" of the section
      | block | text                                    |
      | a     | A set is closed.                        |
      | b     | Both the empty set and X are closed.    |
      | c     | A finite union of closed sets is closed. |
    And 1000 ms pass
    Then the host receives over version "r1"
      | block | text                                    |
      | a     | A set is closed in X.                   |
      | b     | Both the empty set and X are closed.    |
      | c     | A finite union of closed sets is closed. |

  Scenario: The update after one names the version that stands then
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the person types " in X" after "A set is closed"
    And 1000 ms pass
    And the host gives version "r2" of the section
      | block | text                  |
      | a     | A set is closed in X. |
    And the person types "sub" after "A "
    And 1000 ms pass
    Then the host receives over version "r2"
      | block | text                     |
      | a     | A subset is closed in X. |

  # ── Landing ────────────────────────────────────────────────────────────

  Scenario: A section given with a new version shows
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the host gives version "r2" of the section
      | block | text                                 |
      | a     | A set is closed in X.                |
      | b     | Both the empty set and X are closed. |
    Then the editor shows
      | block | text                                 |
      | a     | A set is closed in X.                |
      | b     | Both the empty set and X are closed. |
    And the host receives nothing

  Scenario: A section given again with the same version changes nothing
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the host gives version "r1" of the section
      | block | text                  |
      | a     | A set is closed in X. |
    Then the editor shows
      | block | text             |
      | a     | A set is closed. |

  Scenario: A landed section keeps the text typed in another block
    Given a section editor at version "r1"
      | block | text                                 |
      | a     | A set is closed.                     |
      | b     | Both the empty set and X are closed. |
    When the person types " in X" after "A set is closed"
    And the host gives version "r2" of the section
      | block | text                              |
      | a     | A set is closed.                  |
      | b     | Both the empty set and X are closed sets. |
    Then the editor shows
      | block | text                              |
      | a     | A set is closed in X.             |
      | b     | Both the empty set and X are closed sets. |

  Scenario: Words typed here and words landed in one block both show
    Given a section editor at version "r1"
      | block | text                                         |
      | a     | A set is closed when its complement is open. |
    When the person types " in X" after "A set is closed"
    And the host gives version "r2" of the section
      | block | text                                            |
      | a     | A subset is closed when its complement is open. |
    Then the editor shows
      | block | text                                                 |
      | a     | A subset is closed in X when its complement is open. |

  Scenario: Words changed on both sides keep the typed ones
    Given a section editor at version "r1"
      | block | text                                         |
      | a     | A set is closed when its complement is open. |
    When the person types "ever" after "when"
    And the host gives version "r2" of the section
      | block | text                                       |
      | a     | A set is closed if its complement is open. |
    Then the editor shows
      | block | text                                             |
      | a     | A set is closed whenever its complement is open. |

  Scenario: A block edited here and removed there stays
    Given a section editor at version "r1"
      | block | text                                 |
      | a     | A set is closed.                     |
      | b     | Both the empty set and X are closed. |
    When the person types " in X" after "A set is closed"
    And the host gives version "r2" of the section
      | block | text                                 |
      | b     | Both the empty set and X are closed. |
    Then the editor shows
      | block | text                                 |
      | a     | A set is closed in X.                |
      | b     | Both the empty set and X are closed. |

  Scenario: A host's own merge of a text decides a block changed on both sides
    Given a section editor at version "r1" whose host merges a text to the landed one
      | block | text                                         |
      | a     | A set is closed when its complement is open. |
    When the person types "ever" after "when"
    And the host gives version "r2" of the section
      | block | text                                       |
      | a     | A set is closed if its complement is open. |
    Then the editor shows
      | block | text                                       |
      | a     | A set is closed if its complement is open. |

  Scenario: A landing keeps the caret after the same letter
    Given a section editor at version "r1"
      | block | text                                         |
      | a     | A set is closed when its complement is open. |
    When the person clicks after "A set is closed"
    And the host gives version "r2" of the section
      | block | text                                            |
      | a     | A subset is closed when its complement is open. |
    Then the caret reads "A subset is closed║ when its complement is open."

  Scenario: A landing waits while a composition is under way
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the person clicks after "A set is closed"
    And the person starts a composition
    And the host gives version "r2" of the section
      | block | text                  |
      | a     | A subset is closed.   |
    Then the editor shows
      | block | text             |
      | a     | A set is closed. |

  Scenario: A landing shows once the composition ends
    Given a section editor at version "r1"
      | block | text             |
      | a     | A set is closed. |
    When the person clicks after "A set is closed"
    And the person starts a composition
    And the host gives version "r2" of the section
      | block | text                |
      | a     | A subset is closed. |
    And the person ends the composition
    Then the editor shows
      | block | text                |
      | a     | A subset is closed. |

  # ── Undo ───────────────────────────────────────────────────────────────

  Scenario: Undo keeps what landed since the step
    Given a section editor at version "r1"
      | block | text                                 |
      | a     | A set is closed.                     |
      | b     | Both the empty set and X are closed. |
    When the person types " in X" after "A set is closed"
    And the host gives version "r2" of the section
      | block | text                                      |
      | a     | A set is closed.                          |
      | b     | Both the empty set and X are closed sets. |
    And the person undoes
    Then the editor shows
      | block | text                                      |
      | a     | A set is closed.                          |
      | b     | Both the empty set and X are closed sets. |

  # ── Conflicts ──────────────────────────────────────────────────────────

  Scenario: The conflicts the host gives draw a conflict pill
    Given a section editor at version "r1"
      | block | text                                                                         |
      | a     | A topology on a set X is a collection τ of subsets of X closed under unions. |
    When the host gives the conflict
      | block | before                                                   | your edit                                            |
      | a     | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    Then the editor draws a conflict pill

  Scenario: The merge button writes the editor's merge of a block
    Given a section editor at version "r1"
      | block | text                                                                         |
      | a     | A topology on a set X is a collection τ of subsets of X closed under unions. |
    When the host gives the conflict
      | block | before                                                   | your edit                                            |
      | a     | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    And the person clicks the conflict pill
    And the person presses merge on block "a"
    Then the editor shows
      | block | text                                                                     |
      | a     | A topology on a set X is a family τ of subsets of X closed under unions. |

  Scenario: Done tells the host
    Given a section editor at version "r1"
      | block | text                                                                         |
      | a     | A topology on a set X is a collection τ of subsets of X closed under unions. |
    When the host gives the conflict
      | block | before                                                   | your edit                                            |
      | a     | A topology on a set X is a collection τ of subsets of X. | A topology on a set X is a family τ of subsets of X. |
    And the person clicks the conflict pill
    And the person presses Done
    Then the host is told the conflicts are done
