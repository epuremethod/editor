Feature: Links

  For an author of the course who edits a page and follows its links.

  In a section the person may edit, a click places the caret, so a plain
  click cannot open a link. A command click opens the link's address in a
  new tab, and the caret stays where it was. The command key is ⌘ on
  macOS, where a Ctrl-click opens the context menu, and Ctrl on other
  systems. A link the person may edit shows how to open it on hover.

  In a section the person may only read, a click follows the link, as on
  any page, and the link shows no hint.

  Scenario: A command click on a link opens it in a new tab
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    When the person command-clicks the link "compact"
    Then the browser opens "/compactness" in a new tab
    And the caret is at the end of block "a"

  Scenario: A click on a link places the caret and opens nothing
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    When the person clicks the link "compact"
    Then the browser opens nothing

  Scenario: A link the person may edit shows how to open it on macOS
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    And the system is macOS
    Then the link "compact" has the hint "⌘-click to open"

  Scenario: A link the person may edit shows how to open it on other systems
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    And the system is Linux
    Then the link "compact" has the hint "Ctrl-click to open"

  Scenario: A link the person may only read shows no hint
    Given a section
      | block | text                                                            |
      | a     | A closed subset of a [compact](/compactness) space is compact.║ |
    And the person may only read the section
    Then the link "compact" has no hint
