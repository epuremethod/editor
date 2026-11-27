Feature: Written

  The host writes a text in ink: a markdown text with formulas becomes
  strokes of the pen. They are plain strokes of a sheet. Nothing tells them
  from the person's strokes but their time, which is 0.

  The host gives the font. A font is a file that a command makes once from
  a font's sources. The pen gives two: Hershey and Latin Modern.

  A line font, as Hershey, draws each sign with lines, as a hand writes
  with one line for each letter. It has the accents of French, the Greek
  letters and the signs of math. A formula keeps the layout of MathJax: each
  sign at its place and its size. Each sign is drawn from the font, and a
  letter of a formula is the same letter, slanted. A bar of a fraction or of
  a root is one straight stroke.

  A fill font, as Latin Modern, draws each sign as one paint area, filled
  as the paint brush fills it: its outline and the outlines of its holes
  together. A formula comes from MathJax, with its own signs. A bar is a
  paint area too.

  A text is written in lines no wider than the width it is given. A
  formula between two dollars stays in its line, on the line's base. A
  formula between two pairs of dollars takes a line of its own, at the
  centre. The same text gives the same strokes.

  A sign that has no drawing is refused, with its name, so the host
  writes the text another way.

  # Every font

  Scenario: A long text goes to the next line
    Given the font "Hershey"
    When the host writes a text of 30 words in a width of 600
    Then no stroke is beyond 600
    And the text has several lines, each under the one before

  Scenario: A word is not cut
    Given the font "Latin Modern"
    When the host writes "localement compact" in a width that holds one word
    Then each word is whole on its own line

  Scenario: An index is smaller and lower
    Given the font "Hershey"
    When the host writes "$x_0$"
    Then the strokes of "0" are smaller than the strokes of "x"
    And they are at the right of "x", and lower

  Scenario: A formula stays on the base of its line
    Given the font "Latin Modern"
    When the host writes "sur $X$ entier"
    Then the strokes of "X" stand on the base of the line of "sur"

  Scenario: A display formula takes its own line, at the centre
    Given the font "Hershey"
    When the host writes "Alors $$f^{-1}(U) \in \mathcal{T}_X$$ pour tout ouvert $U$." in a width of 600
    Then the formula is alone on its line
    And its middle is at 300

  Scenario: The same text gives the same strokes
    Given the font "Latin Modern"
    When the host writes "Théorème de Heine" twice
    Then the two results are the same

  Scenario: The written strokes have the time 0
    Given the font "Hershey"
    When the host writes "Unicité"
    Then each stroke has the time 0

  Scenario: A formula that cannot be read is refused
    Given the font "Hershey"
    When the host writes "$\frac{a}{$"
    Then the host is refused with the reason of the formula

  # A line font

  Scenario: A line font writes a word with lines
    Given the font "Hershey"
    When the host writes "Unicité" at the height 28
    Then each of the 7 letters has a stroke at least
    And no stroke is a paint area
    And the strokes stay between the top and the base of the line, but the accent
    And the letters follow each other from left to right

  Scenario: An accent is a stroke over its letter
    Given the font "Hershey"
    When the host writes "é"
    Then a stroke is over the strokes of "e"

  Scenario: A letter of a formula is slanted
    Given the font "Hershey"
    When the host writes "x $x$"
    Then the second "x" leans to the right, and the first does not

  Scenario: A fraction is over a straight stroke
    Given the font "Hershey"
    When the host writes "$\frac{a}{b}$"
    Then the strokes of "a" are over a straight stroke
    And the strokes of "b" are under it

  Scenario: A sign that the line font lacks is refused
    Given the font "Hershey"
    When the host writes "$\bigotimes$"
    Then the host is refused with "The sign ⨂ (U+2A02) has no drawing: write it another way."

  Scenario: A round letter of a line font is curved
    Given the font "Hershey"
    When the host writes "o"
    Then the strokes of "o" are curves

  Scenario: A curve goes through the points of the font
    Given the font "Hershey"
    When the host writes "S"
    Then every point of the drawing of "S" is on its strokes

  Scenario: A sharp corner of a line font stays sharp
    Given the font "Hershey"
    When the host writes "√"
    Then the stroke of "√" turns sharply at its bottom

  Scenario: A straight line of a line font stays straight
    Given the font "Hershey"
    When the host writes "I"
    Then the strokes of "I" are straight

  # A fill font

  Scenario: A fill font writes a word with paint areas
    Given the font "Latin Modern"
    When the host writes "Unicité" at the height 28
    Then each of the 7 letters is one paint area
    And the letters follow each other from left to right

  Scenario: The hole of a letter stays empty
    Given the font "Latin Modern"
    When the host writes "o"
    Then the middle of "o" is not painted

  Scenario: A letter of a formula comes from MathJax
    Given the font "Latin Modern"
    When the host writes "x $x$"
    Then the first "x" comes from the font
    And the second "x" comes from MathJax

  Scenario: A fraction is over a bar
    Given the font "Latin Modern"
    When the host writes "$\frac{a}{b}$"
    Then the strokes of "a" are over a bar
    And the strokes of "b" are under it

  Scenario: A sign that the fill font lacks is refused
    Given the font "Latin Modern"
    When the host writes "☃"
    Then the host is refused with "The sign ☃ (U+2603) has no drawing: write it another way."
