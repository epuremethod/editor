Feature: Footnotes

  For the author of a page who adds a note under a claim, as the notes of
  the course do under a definition.

  A footnote is written as GitHub writes it. `[^cover]` in a paragraph is a
  reference. A block that starts with `[^cover]: ` is its definition, and
  its text may go on in lines indented by two or four spaces. A reference
  draws its number, a link to its definition. The number is the order of
  the first reference to that label in the document. A definition draws
  where it is written: its number, its text and a link back. In these
  scenarios `\n` is a line break of the text.

  Scenario: A reference draws its number as a link to its definition
    Given a markdown field "A space is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets whose union is X.\n" that the person may only read
    Then the reference "cover" draws "<sup class='footnote-ref'><a href='#fn-cover' id='fnref-cover'>1</a></sup>"

  Scenario: A definition draws its number, its text and a link back
    Given a markdown field "A space is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets whose union is X.\n" that the person may only read
    Then the definition "cover" draws "<div class='footnote' id='fn-cover'><span class='footnote__number'>1</span> An open cover of X is a family of open sets whose union is X. <a href='#fnref-cover' class='footnote__back'>↩</a></div>"

  Scenario: References take their numbers in the order of the first reference to each label
    Given a markdown field "A set is open[^open] when it holds a ball around each of its points.\n\nA union of open[^open] sets is open, and X is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets whose union is X.\n\n[^open]: In a metric space.\n" that the person may only read
    Then the references draw the numbers "1, 1, 2"
    And the definitions draw the numbers "2, 1"

  Scenario: A reference with no definition stays as text
    Given a markdown field "A space is compact[^cover] when every open cover has a finite subcover.\n" that the person may only read
    Then the field reads "A space is compact[^cover] when every open cover has a finite subcover."

  Scenario: A definition that no reference names draws no number
    Given a markdown field "A space is compact when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets whose union is X.\n" that the person may only read
    Then the definition "cover" draws no number

  Scenario: The text of a definition takes its marks
    Given a markdown field "A space is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An **open cover** of X is a family of open sets whose union is X.\n" that the person may only read
    Then the definition "cover" holds "<strong>open cover</strong>"

  Scenario: The caret in a reference shows its source
    Given a markdown field "A space is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets whose union is X.\n"
    When the person clicks after "compact"
    And the person presses "ArrowRight"
    Then the reference "cover" shows "[^cover]"

  Scenario: The caret that leaves a reference hides its source
    Given a markdown field "A space is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets whose union is X.\n"
    When the person clicks after "compact"
    And the person presses "ArrowRight"
    And the person clicks after "finite"
    Then the reference "cover" shows "1"

  Scenario: Footnotes the person leaves alone keep their bytes
    Given a markdown field "A space is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets\n    whose union is X.\n"
    When the person types " Hausdorff" after "A"
    Then the host receives "A Hausdorff space is compact[^cover] when every open cover has a finite subcover.\n\n[^cover]: An open cover of X is a family of open sets\n    whose union is X.\n"
