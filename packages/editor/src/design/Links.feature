Feature: Links

  For an author of the course who edits a page and follows its links.

  In a section the person may edit, a click places the caret, so a click
  cannot open a link. A caret in a link shows the link's card under it:
  the address, and three buttons, Open, Edit and Remove. A command click
  is a click, and opens nothing.

  Open follows the link. A host that follows links receives the address.
  With no such host, an address on the same site opens in the same tab,
  and an address on another site opens in a new tab. The caret stays.

  Edit turns the address into a field. Enter writes the new address, and
  Escape keeps the old one. An empty address removes the link. Remove
  keeps the words of the link and removes the link around them.

  Escape closes the card, and so does a caret that leaves the link.

  In a section the person may only read, a click follows the link, as on
  any page, and no card shows.

  # ── The card ───────────────────────────────────────────────────────────

  Scenario: A caret in a link shows its card
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    Then the card shows "/compactness"

  Scenario: A caret outside a link shows no card
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    Then no card shows

  Scenario: A click on a link shows its card
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    When the person clicks the link "compact"
    Then the card shows "/compactness"

  Scenario: A click on a link opens nothing
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    When the person clicks the link "compact"
    Then the browser opens nothing

  Scenario: A command click on a link opens nothing
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    When the person command-clicks the link "compact"
    Then the browser opens nothing

  Scenario: A link the person may edit shows no hint
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    Then the link "compact" has no hint

  # ── Open ───────────────────────────────────────────────────────────────

  Scenario: Open gives the address to a host that follows links
    Given a section with a host that follows links
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses "Open" in the card
    Then the host follows "/compactness"

  Scenario: Open keeps the caret in the link
    Given a section with a host that follows links
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses "Open" in the card
    Then the caret reads "A closed subset of a comp║act space is compact."

  Scenario: Open goes to an address on the same site in the same tab
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses "Open" in the card
    Then the browser goes to "/compactness" in the same tab

  Scenario: Open opens an address on another site in a new tab
    Given a section
      | block | text                                                                                  |
      | a     | The proof follows [Mun║kres](https://example.org/topology/compactness), chapter 3. |
    When the person presses "Open" in the card
    Then the browser opens "https://example.org/topology/compactness" in a new tab

  # ── Edit and Remove ────────────────────────────────────────────────────

  Scenario: Edit writes a new address
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses "Edit" in the card
    And the person writes "/compact-spaces" in the address and presses Enter
    Then block "a" reads "A closed subset of a [compact](/compact-spaces) space is compact."

  Scenario: Escape in the address keeps the old address
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses "Edit" in the card
    And the person writes "/compact-spaces" in the address and presses Escape
    Then block "a" reads "A closed subset of a [compact](/compactness) space is compact."

  Scenario: An empty address removes the link
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses "Edit" in the card
    And the person writes "" in the address and presses Enter
    Then block "a" reads "A closed subset of a compact space is compact."

  Scenario: Remove keeps the words of the link
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses "Remove" in the card
    Then block "a" reads "A closed subset of a compact space is compact."

  # ── Closing the card ───────────────────────────────────────────────────

  Scenario: Escape closes the card
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person presses Escape
    Then no card shows

  Scenario: A caret that leaves the link closes the card
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    When the person moves the caret to the end of block "a"
    Then no card shows

  # ── A reader ───────────────────────────────────────────────────────────

  Scenario: A link the person may only read shows no card
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [comp║act](/compactness) space is compact. |
    And the person may only read the section
    Then no card shows
