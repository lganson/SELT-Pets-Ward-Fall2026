Feature: Comments

  Background:
    Given "mowgli_mom" has a published post "Weekend care"
    And I am logged in as "sam_sits"

  Scenario: Sitter asks a question on a post
    When I comment "Is the cat OK with dogs?" on "Weekend care"
    Then I should see my comment with my name and the time

  Scenario: Author deletes their comment
    Given I commented "Is the cat OK with dogs?" on "Weekend care"
    When I delete my comment
    Then I should not see "Is the cat OK with dogs?"

  Scenario: Empty comment
    When I submit an empty comment on "Weekend care"
    Then I should see "Comment can't be blank"
