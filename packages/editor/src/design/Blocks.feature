Feature: Blocks in a section

  For the host that joins the blocks of several packages, such as
  minidoc's drawings and a course's own theorems.

  The host gives a list of blocks. Each blocks names `:::` blocks, callout
  kinds, notations and shortcuts, and draws atoms by format. When two
  blocks name the same thing, the later blocks win.

  Background:
    Given a section
      | block | text                                                 |
      | a     | :: {{a1}}                                            |
      | b     | :: {{a2}}                                            |
      | c     | ::: lemma                                            |
      | d     | > Every closed subset of a compact space is compact. |
    And its atoms
      | atom | format  | value                                |
      | a1   | drawing | ::: states\nopen -> closed\n:::      |
      | a2   | schema  | ::: schema\nSection compactness\n::: |
    And blocks
      | blocks | colon          | kind             | format  | draws         |
      | 1      | states=drawing | theorem: Theorem | drawing | a states card |
      | 1      |                |                  | schema  | a plain card  |
      | 2      | schema=schema  | lemma: Lemma     | schema  | a schema card |

  Scenario: A section draws the atom of each blocks
    Then atom "a1" draws a states card

  Scenario: The later blocks win a format that both draw
    Then atom "a2" draws a schema card

  Scenario: A callout of a kind from the second blocks draws its label
    Then callout "c" draws the label "Lemma"
