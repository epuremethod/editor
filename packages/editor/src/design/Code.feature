Feature: Code in colours

  For a host that colours its code blocks, such as a page of the course
  that shows a program in two languages, and for the person who types in
  them.

  The host gives the view a `highlight` function. The view calls it for
  each code block with the block's language and code, and with the
  language of the code block directly before it and directly after it. A
  neighbour that is not a code block gives no language. The host answers
  with HTML, with attributes, with both, or with nothing.

  The HTML is the code with spans around its words. Its text is the code,
  character for character. The attributes go on the code block. A class is
  added to the class of the code block, and the id stays the editor's.

  A view the person may only read draws the HTML in place of the code. Its
  page holds the code one time.

  A view the person edits keeps the code as plain text and draws the HTML
  in a layer over it. The layer counts as nothing: the caret, the selection
  and the input see only the plain text. The layer starts with the language
  line, hidden, so it wraps as the code does. It is inert, and a screen
  reader does not read it. The code block carries `data-highlighted`, which
  a stylesheet uses to make the plain text transparent.

  With no function, or with an answer of nothing, a code block draws as it
  does with no host.

  The host of these scenarios wraps `return` in a span of class
  `token keyword` and a name before a bracket in a span of class
  `token function`. It gives the class `language-` and the language. The
  host that marks pairs gives no HTML. It gives `data-pair` with the two
  languages to a code block that has a code block before it or after it.

  # ── Read-only ──────────────────────────────────────────────────────────

  Scenario: A code block with no highlight draws its code as text
    Given a text "```python\nfinite(cover)\n```\n" to read
    Then code block 1 holds no span
    And code block 1 holds no layer

  Scenario: A read-only code block draws its host's spans in place
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n" to read
    Then code block 1 holds a span of class "token function" with "finite"
    And code block 1 holds no layer
    And code block 1 holds "finite(cover)" one time

  Scenario: A code block takes its host's attributes
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n" to read
    Then code block 1 has class "code language-python"

  Scenario: A host that answers nothing leaves a code block as text
    Given a host that highlights only python
    And a text "```rescript\nlet cover = balls\n```\n" to read
    Then code block 1 holds no span
    And code block 1 has class "code"

  Scenario: A code block the host turns read-only draws its host's spans in place
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n"
    When the host turns the edit off
    Then code block 1 holds a span of class "token function" with "finite"
    And code block 1 holds no layer

  Scenario: A server draws a read-only code block as its browser does
    Given a host that highlights code
    And a text "```python\nreturn finite(cover)\n```\n" to read
    Then the page takes the server's HTML with no error

  # ── Editing ────────────────────────────────────────────────────────────

  Scenario: An editable code block keeps its code as text under a layer of spans
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n"
    Then the layer of code block 1 holds a span of class "token function" with "finite"
    And code block 1 holds no span outside its layer
    And code block 1 is highlighted

  Scenario: A layer is inert and hidden from a screen reader
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n"
    Then the layer of code block 1 is inert
    And the layer of code block 1 is hidden from a screen reader

  Scenario: A layer starts with a hidden language line
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n"
    Then the layer of code block 1 has the text "python\nfinite(cover)"

  Scenario: A layer counts as nothing in the text
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n"
    When the person types " # a test" at the end of code block 1
    Then the host receives "```python\nfinite(cover) # a test\n```\n"

  Scenario: A word typed in a code block is coloured in its layer
    Given a host that highlights code
    And a text "```python\nfinite(cover)\n```\n"
    When the person types "return " at the start of the code of code block 1
    Then the layer of code block 1 holds a span of class "token keyword" with "return"
    And the caret is after "return " in code block 1

  Scenario: An editable code block with no answer has no layer
    Given a host that highlights only python
    And a text "```rescript\nlet cover = balls\n```\n"
    Then code block 1 holds no layer
    And code block 1 is not highlighted

  Scenario: A server draws an editable code block as its browser does
    Given a host that highlights code
    And a text "```python\nreturn finite(cover)\n```\n"
    Then the page takes the server's HTML with no error

  # ── Neighbours ─────────────────────────────────────────────────────────

  Scenario: Two code blocks in a row each receive the language of the other
    Given a host that marks pairs
    And a text "```typescript\nconst cover = balls\n```\n\n```rescript\nlet cover = balls\n```\n"
    Then code block 1 has attribute "data-pair" with "typescript rescript"
    And code block 2 has attribute "data-pair" with "typescript rescript"

  Scenario: A paragraph between two code blocks parts them
    Given a host that marks pairs
    And a text "```typescript\nconst cover = balls\n```\n\nThe same cover in ReScript:\n\n```rescript\nlet cover = balls\n```\n"
    Then code block 1 has no attribute "data-pair"
    And code block 2 has no attribute "data-pair"

  Scenario: A language changed in a code block draws its neighbour again
    Given a host that marks pairs
    And a text "```typescript\nconst cover = balls\n```\n\n```rescript\nlet cover = balls\n```\n"
    When the person changes the language of code block 2 to "python"
    Then code block 1 has attribute "data-pair" with "typescript python"

  Scenario: A code block removed takes its language from its neighbour
    Given a host that marks pairs
    And a text "```typescript\nconst cover = balls\n```\n\n```rescript\nlet cover = balls\n```\n"
    When the host gives the text "```typescript\nconst cover = balls\n```\n"
    Then code block 1 has no attribute "data-pair"
