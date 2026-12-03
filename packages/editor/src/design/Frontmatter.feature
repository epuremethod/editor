Feature: The frontmatter of a markdown text

  For an app that keeps notes of the course as markdown texts, each with a
  few settings at the top, and for the person who writes them.

  A markdown text may start with a frontmatter, between two `---` lines.
  The engine of a markdown text holds the text with no drawing. It reads
  the frontmatter through an encoder and exposes it as a value. The
  encoder is YAML unless the host gives its own, for JSON or any other
  format. The host gives a parser, and the value is what the parser
  answers. With no parser, the value is the frontmatter as it reads. In
  these scenarios `\n` is a line break of the text.

  In these scenarios the notes are an engine with the parser of the host's
  settings: a chapter, which is a number, and whether the notes are
  revised. The parser refuses a frontmatter whose chapter is no number.

  A change to the value is an edit. The host receives the whole text with
  the frontmatter written again, after the same pause as a typed letter.
  The YAML encoder writes only the changed value: a key the value does not
  hold, the order of the keys, a comment, the spaces and the text under
  the frontmatter keep their bytes.

  A frontmatter that the parser refuses gives no value, and stays as it
  was. A text with no frontmatter gives no value either, unless the host
  gives a default. The default is written at the first change of the
  value. A default never replaces a frontmatter the parser refused.

  A new text from the host changes the value in place, so a reader of one
  setting runs again only when that setting changes. A new text merges
  with a change the host has not received yet, key by key: a setting
  changed on one side takes that side's value, and the host's own change
  stays where both sides changed the same setting. The base of the merge
  is the last text the host gave or received, unless the host names
  another one with the new text.

  A markdown field shows the frontmatter as fields above the text, one for
  each key, in the order of the file. A text is a line of markdown, so it
  can hold inline math. A number, a date and a yes or no each have a field
  of their kind. A text of the form `2026-12-01` is a date. The host may
  turn the fields off and draw the value itself. The fields keep writing
  when their host draws again, as when the host sets its own state at
  mount.

  A list of texts is a list of lines, one for each item. Enter in an item
  adds an item after it. Backspace at the start of an empty item removes
  it, and at the start of another item joins it to the item before. A
  changed item writes only its own bytes. An added or a removed item writes
  the list again in its form: one item on each line, or all the items
  between brackets. Any other list, and a map, show as their YAML, and the
  person cannot change them there.

  # ── The value ──────────────────────────────────────────────────────────

  Scenario: The frontmatter gives the host its settings
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    Then the settings read
      | key     | value |
      | chapter | 2     |
      | revised | false |

  Scenario: Notes that load give the host nothing
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    Then the host receives nothing

  Scenario: A frontmatter the parser refuses gives no settings
    Given notes "---\nchapter: two\nrevised: false\n---\n\n# Compactness\n"
    Then the notes have no settings

  Scenario: A frontmatter that is a list gives no settings
    Given notes "---\n- compact\n- connected\n---\n\n# Compactness\n"
    Then the notes have no settings

  Scenario: A text with no frontmatter gives no settings
    Given notes "# Compactness\n\nThe circle is compact.\n"
    Then the notes have no settings

  Scenario: An engine with no parser gives the frontmatter as it reads
    Given a markdown text "---\nchapter: 2\nspace: the unit circle\n---\n\n# Compactness\n"
    Then the value reads
      | key     | value           |
      | chapter | 2               |
      | space   | the unit circle |

  # ── A change to the value ──────────────────────────────────────────────

  Scenario: A changed setting gives the host the whole text
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n\nThe circle is compact.\n"
    When the host sets "revised" to true
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n\nThe circle is compact.\n"

  Scenario: A setting given the value it has gives the host nothing
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the host sets "revised" to false
    Then the host receives nothing

  Scenario: A change keeps a key the settings do not hold
    Given notes "---\nchapter: 2\nspace: the unit circle\nrevised: false\n---\n\n# Compactness\n"
    When the host sets "chapter" to 3
    Then the host receives "---\nchapter: 3\nspace: the unit circle\nrevised: false\n---\n\n# Compactness\n"

  Scenario: A change keeps the order of the keys
    Given notes "---\nrevised: false\nchapter: 2\n---\n\n# Compactness\n"
    When the host sets "chapter" to 3
    Then the host receives "---\nrevised: false\nchapter: 3\n---\n\n# Compactness\n"

  Scenario: A change keeps a comment
    Given notes "---\n# Heine-Borel is in chapter 3.\nchapter: 2\nrevised: false # after the exam\n---\n\n# Compactness\n"
    When the host sets "revised" to true
    Then the host receives "---\n# Heine-Borel is in chapter 3.\nchapter: 2\nrevised: true # after the exam\n---\n\n# Compactness\n"

  Scenario: A change keeps the spaces of the frontmatter
    Given notes "---\nchapter:   2\nrevised:  false\n---\n\n# Compactness\n"
    When the host sets "revised" to true
    Then the host receives "---\nchapter:   2\nrevised:  true\n---\n\n# Compactness\n"

  Scenario: A change keeps the bytes of the text under the frontmatter
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n\nA space is compact when every open cover\nhas a finite subcover.\n"
    When the host sets "revised" to true
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\n\nA space is compact when every open cover\nhas a finite subcover.\n"

  Scenario: Two changed settings give the host both
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the host sets "chapter" to 3
    And the host sets "revised" to true
    Then the host receives "---\nchapter: 3\nrevised: true\n---\n\n# Compactness\n"

  # ── The host's encoder ─────────────────────────────────────────────────
  # The encoder of these scenarios reads lines of the form `key = value`.

  Scenario: The host's encoder reads the frontmatter
    Given notes "---\nchapter = 2\nrevised = false\n---\n\n# Compactness\n" with the host's encoder
    Then the settings read
      | key     | value |
      | chapter | 2     |
      | revised | false |

  Scenario: The host's encoder writes a changed setting
    Given notes "---\nchapter = 2\nrevised = false\n---\n\n# Compactness\n" with the host's encoder
    When the host sets "revised" to true
    Then the host receives "---\nchapter = 2\nrevised = true\n---\n\n# Compactness\n"

  Scenario: A frontmatter the encoder does not read gives no settings
    Given notes "---\nchapter: [2\n---\n\n# Compactness\n"
    Then the notes have no settings

  # ── The pause ──────────────────────────────────────────────────────────

  Scenario: A changed setting gives the host nothing before the pause ends
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n" that pause 300 ms
    When the host sets "revised" to true
    And 299 ms pass
    Then the host receives nothing

  Scenario: A changed setting gives the host the text when the pause ends
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n" that pause 300 ms
    When the host sets "revised" to true
    And 300 ms pass
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"

  Scenario: The host asks for the text before the pause ends
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n" that pause 300 ms
    When the host sets "revised" to true
    And the host asks for the text at once
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"

  Scenario: Notes that close give the host the changed setting
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n" that pause 300 ms
    When the host sets "revised" to true
    And the host closes the notes
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"

  # ── A frontmatter the parser refuses ───────────────────────────────────

  Scenario: An edit of the text keeps a frontmatter the parser refuses
    Given a markdown field over notes "---\nchapter: two\nrevised: false\n---\n\nThe circle is compact.\n"
    When the person types " unit" after "The"
    Then the host receives "---\nchapter: two\nrevised: false\n---\n\nThe unit circle is compact.\n"

  Scenario: A default does not replace a frontmatter the parser refuses
    Given notes "---\nchapter: two\n---\n\n# Compactness\n" with the default settings
      | key     | value |
      | chapter | 1     |
      | revised | false |
    Then the notes have no settings

  # ── A default ──────────────────────────────────────────────────────────

  Scenario: A text with no frontmatter takes the host's default
    Given notes "The circle is compact.\n" with the default settings
      | key     | value |
      | chapter | 1     |
      | revised | false |
    Then the settings read
      | key     | value |
      | chapter | 1     |
      | revised | false |

  Scenario: A default gives the host nothing
    Given notes "The circle is compact.\n" with the default settings
      | key     | value |
      | chapter | 1     |
      | revised | false |
    Then the host receives nothing

  Scenario: The first changed setting writes the default at the top of the text
    Given notes "The circle is compact.\n" with the default settings
      | key     | value |
      | chapter | 1     |
      | revised | false |
    When the host sets "revised" to true
    Then the host receives "---\nchapter: 1\nrevised: true\n---\n\nThe circle is compact.\n"

  Scenario: An edit of the text does not write the default
    Given a markdown field over notes "The circle is compact.\n" with the default settings
      | key     | value |
      | chapter | 1     |
      | revised | false |
    When the person types " unit" after "The"
    Then the host receives "The unit circle is compact.\n"

  # ── A new text ─────────────────────────────────────────────────────────

  Scenario: A new text from the host changes the settings
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the host gives the notes "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"
    Then the settings read
      | key     | value |
      | chapter | 2     |
      | revised | true  |

  Scenario: A new text from the host gives the host nothing
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the host gives the notes "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"
    Then the host receives nothing

  Scenario: A reader of a setting that changed runs again
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    And a reader of "revised"
    When the host gives the notes "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"
    Then the reader of "revised" ran 1 times

  Scenario: A reader of a setting that stays does not run again
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    And a reader of "chapter"
    When the host gives the notes "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"
    Then the reader of "chapter" ran 0 times

  Scenario: A new text whose frontmatter the parser refuses takes the settings away
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the host gives the notes "---\nchapter: two\nrevised: false\n---\n\n# Compactness\n"
    Then the notes have no settings

  Scenario: The text the host received, given back, changes no setting
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    And a reader of "revised"
    When the host sets "revised" to true
    And the host gives the notes "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"
    Then the reader of "revised" ran 1 times
    And the host received 1 texts

  # ── A new text over a change the host has not received ─────────────────

  Scenario: A changed setting stays when a new text changes the text under it
    Given notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact.\n" that pause 300 ms
    When the host sets "revised" to true
    And the host gives the notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact and connected.\n"
    And 300 ms pass
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\nThe circle is compact and connected.\n"

  Scenario: A changed setting and a new text that changes another setting both stay
    Given notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact.\n" that pause 300 ms
    When the host sets "revised" to true
    And the host gives the notes "---\nchapter: 3\nrevised: false\n---\n\nThe circle is compact.\n"
    And 300 ms pass
    Then the host receives "---\nchapter: 3\nrevised: true\n---\n\nThe circle is compact.\n"

  Scenario: The host's change stays where the new text changed the same setting
    Given notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact.\n" that pause 300 ms
    When the host sets "chapter" to 3
    And the host gives the notes "---\nchapter: 4\nrevised: false\n---\n\nThe circle is compact.\n"
    And 300 ms pass
    Then the host receives "---\nchapter: 3\nrevised: false\n---\n\nThe circle is compact.\n"

  Scenario: A typed word stays when a new text changes a setting
    Given a markdown field over notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact.\n" that pause 300 ms
    When the person types " unit" after "The"
    And the host gives the notes "---\nchapter: 2\nrevised: true\n---\n\nThe circle is compact.\n"
    And 300 ms pass
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\nThe unit circle is compact.\n"

  # ── A new text over a text the host did not save ───────────────────────
  # The host names the base when the text it received was not saved: the
  # new text was then made over an older one.

  Scenario: Words the host received and did not save stay when it names the saved text as the base
    Given a markdown field over notes "The circle is compact.\n"
    When the person types " unit" after "The"
    And the host gives the notes "The circle is compact.\n\nThe real line is not.\n" over "The circle is compact.\n"
    Then the host receives "The unit circle is compact.\n\nThe real line is not.\n"

  Scenario: With no base named, the text the host received is the base
    Given a markdown field over notes "The circle is compact.\n"
    When the person types " unit" after "The"
    And the host gives the notes "The circle is compact.\n\nThe real line is not.\n"
    Then the field reads "The circle is compact.The real line is not."

  Scenario: A setting the host received and did not save stays when it names the saved text as the base
    Given notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the host sets "revised" to true
    And the host gives the notes "---\nchapter: 3\nrevised: false\n---\n\n# Compactness\n" over "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    Then the host receives "---\nchapter: 3\nrevised: true\n---\n\n# Compactness\n"

  Scenario: A block in another spelling that nobody edited goes when the host names the base
    Given a markdown field over notes "An *open* set holds a ball around each of its points.\n\nThe real line is not compact.\n"
    When the host gives the notes "The real line is not compact.\n" over "An *open* set holds a ball around each of its points.\n\nThe real line is not compact.\n"
    Then the field reads "The real line is not compact."

  # ── The engine and the field ───────────────────────────────────────────

  Scenario: A field over the host's notes gives the host each edit through the notes
    Given a markdown field over notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact.\n"
    When the person types " unit" after "The"
    Then the host receives "---\nchapter: 2\nrevised: false\n---\n\nThe unit circle is compact.\n"

  Scenario: A typed letter and a changed setting in one pause give the host one text
    Given a markdown field over notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact.\n" that pause 300 ms
    When the person types " unit" after "The"
    And the host sets "revised" to true
    And 300 ms pass
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\nThe unit circle is compact.\n"
    And the host received 1 texts

  Scenario: A field with its fields off shows no field
    Given a markdown field over notes "---\nchapter: 2\nrevised: false\n---\n\nThe circle is compact.\n" with its fields off
    Then the field shows no field of the frontmatter

  # ── The fields ─────────────────────────────────────────────────────────

  Scenario: A markdown field shows a field for each key, by the kind of its value
    Given a markdown field "---\nchapter: 2\nspace: the unit circle\nrevised: false\ndue: 2026-12-01\n---\n\n# Compactness\n"
    Then the field shows the fields
      | key     | kind      | value           |
      | chapter | number    | 2               |
      | space   | text      | the unit circle |
      | revised | yes or no | no              |
      | due     | date      | 2026-12-01      |

  Scenario: A text with no frontmatter shows no field
    Given a markdown field "# Compactness\n\nThe circle is compact.\n"
    Then the field shows no field of the frontmatter

  Scenario: The fields stay out of the text the person edits
    Given a markdown field "---\nchapter: 2\n---\n\nThe circle is compact.\n"
    Then the field reads "The circle is compact."

  Scenario: A changed text field gives the host the whole text
    Given a markdown field "---\nchapter: 2\nspace: the unit circle\n---\n\n# Compactness\n"
    When the person writes "the closed interval" in the field "space"
    Then the host receives "---\nchapter: 2\nspace: the closed interval\n---\n\n# Compactness\n"

  Scenario: A changed number field writes a number
    Given a markdown field "---\nchapter: 2\nspace: the unit circle\n---\n\n# Compactness\n"
    When the person writes "3" in the field "chapter"
    Then the host receives "---\nchapter: 3\nspace: the unit circle\n---\n\n# Compactness\n"

  Scenario: A number field with no number in it changes nothing
    Given a markdown field "---\nchapter: 2\n---\n\n# Compactness\n"
    When the person writes "" in the field "chapter"
    Then the host receives nothing

  Scenario: A text field keeps a text that reads as a number
    Given a markdown field "---\nspace: the unit circle\n---\n\n# Compactness\n"
    When the person writes "2" in the field "space"
    Then the host receives "---\nspace: '2'\n---\n\n# Compactness\n"

  Scenario: A ticked box writes true
    Given a markdown field "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the person ticks the field "revised"
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"

  Scenario: A changed date field writes the date
    Given a markdown field "---\nchapter: 2\ndue: 2026-12-01\n---\n\n# Compactness\n"
    When the person chooses "2026-12-15" in the field "due"
    Then the host receives "---\nchapter: 2\ndue: 2026-12-15\n---\n\n# Compactness\n"

  Scenario: A text field draws its inline math
    Given a markdown field "---\nspace: the unit circle $S^1$\n---\n\n# Compactness\n"
    Then the field "space" draws the math "S^1"

  # ── A list ─────────────────────────────────────────────────────────────

  Scenario: A list of texts shows one line for each item
    Given a markdown field "---\nchapter: 2\nspaces:\n  - the unit circle\n  - the closed interval\n---\n\n# Compactness\n"
    Then the field shows the fields
      | key     | kind   | value                                 |
      | chapter | number | 2                                     |
      | spaces  | list   | the unit circle\nthe closed interval |

  Scenario: A changed item writes only that item
    Given a markdown field "---\nspaces:\n    - the unit circle\n    - the closed interval\n---\n\n# Compactness\n"
    When the person types " in the plane" after "the unit circle" in the field "spaces"
    Then the host receives "---\nspaces:\n    - the unit circle in the plane\n    - the closed interval\n---\n\n# Compactness\n"

  Scenario: A changed item keeps a comment beside another item
    Given a markdown field "---\nspaces:\n  - the unit circle\n  - the closed interval # Heine-Borel\n---\n\n# Compactness\n"
    When the person types " in the plane" after "the unit circle" in the field "spaces"
    Then the host receives "---\nspaces:\n  - the unit circle in the plane\n  - the closed interval # Heine-Borel\n---\n\n# Compactness\n"

  Scenario: Enter in an item adds an item after it
    Given a markdown field "---\nspaces:\n  - the unit circle\n  - the closed interval\n---\n\n# Compactness\n"
    When the person presses Enter after "the unit circle" in the field "spaces"
    And the person types "the real line"
    Then the host receives "---\nspaces:\n  - the unit circle\n  - the real line\n  - the closed interval\n---\n\n# Compactness\n"

  Scenario: Backspace at the start of an empty item removes it
    Given a markdown field "---\nspaces:\n  - the unit circle\n  - ''\n  - the closed interval\n---\n\n# Compactness\n"
    When the person presses Backspace in item 2 of the field "spaces"
    Then the host receives "---\nspaces:\n  - the unit circle\n  - the closed interval\n---\n\n# Compactness\n"

  Scenario: Backspace at the start of an item joins it to the item before
    Given a markdown field "---\nspaces:\n  - the unit circle\n  - the closed interval\n---\n\n# Compactness\n"
    When the person presses Backspace before "the closed interval" in the field "spaces"
    Then the host receives "---\nspaces:\n  - the unit circlethe closed interval\n---\n\n# Compactness\n"

  Scenario: An added item keeps the form of a list between brackets
    Given a markdown field "---\nspaces: [the unit circle, the closed interval]\n---\n\n# Compactness\n"
    When the person presses Enter after "the closed interval" in the field "spaces"
    And the person types "the real line"
    Then the host receives "---\nspaces: [the unit circle, the closed interval, the real line]\n---\n\n# Compactness\n"

  Scenario: A list with a number shows as its YAML
    Given a markdown field "---\nchapters: [2, 3]\n---\n\n# Compactness\n"
    Then the field shows the fields
      | key      | kind | value      |
      | chapters | YAML | - 2\n- 3 |

  Scenario: The person cannot change a list with a number
    Given a markdown field "---\nchapters: [2, 3]\n---\n\n# Compactness\n"
    Then the field "chapters" is read-only

  Scenario: A map shows as its YAML
    Given a markdown field "---\nspace:\n  name: the unit circle\n  compact: true\n---\n\n# Compactness\n"
    Then the field shows the fields
      | key   | kind | value                                 |
      | space | YAML | name: the unit circle\ncompact: true |

  Scenario: A person who may only read cannot change an item
    Given a markdown field "---\nspaces:\n  - the unit circle\n  - the closed interval\n---\n\n# Compactness\n" that the person may only read
    Then the field "spaces" is read-only

  Scenario: A change beside a list keeps the list's bytes
    Given a markdown field "---\nchapter: 2\nspaces:\n  - the unit circle\n  - the closed interval\n---\n\n# Compactness\n"
    When the person writes "3" in the field "chapter"
    Then the host receives "---\nchapter: 3\nspaces:\n  - the unit circle\n  - the closed interval\n---\n\n# Compactness\n"

  Scenario: A field still writes after its host draws again at mount
    Given fields over notes "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n" in a host that draws again at mount
    When the person ticks the field "revised"
    Then the host receives "---\nchapter: 2\nrevised: true\n---\n\n# Compactness\n"

  Scenario: A new text from the host shows in its field
    Given a markdown field "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    When the host gives the field "---\nchapter: 3\nrevised: false\n---\n\n# Compactness\n"
    Then the field shows the fields
      | key     | kind      | value |
      | chapter | number    | 3     |
      | revised | yes or no | no    |

  Scenario: A new text with a new key shows a new field
    Given a markdown field "---\nchapter: 2\n---\n\n# Compactness\n"
    When the host gives the field "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n"
    Then the field shows the fields
      | key     | kind      | value |
      | chapter | number    | 2     |
      | revised | yes or no | no    |

  Scenario: A person who may only read cannot change a field
    Given a markdown field "---\nchapter: 2\nrevised: false\n---\n\n# Compactness\n" that the person may only read
    Then the field "chapter" is read-only
