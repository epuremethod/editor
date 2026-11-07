Feature: A section editor

  For a host that draws several sections on one page, such as the pages
  of a course's docs, and for the person who types in them.

  A host may give a section editor a prefix, so that the blocks of two
  editors on one page never share an id in the DOM. The prefix goes before
  each block's id, and the editor reads what is typed through it.

  Scenario: A section editor given a prefix takes what is typed
    Given a section editor with the prefix "s1-"
      | block | text                                   |
      | a     | An open set is a union of open balls.║ |
    When the person types "An open set is a union of open balls in X.║"
    Then block "a" holds "An open set is a union of open balls in X."
