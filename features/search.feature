Feature: Search care requests

  Background:
    Given I am logged in as "sam_sits" with a sitter profile
    And there are published posts "Dog walking downtown" and "Cat sitting for Mowgli"

  Scenario: Sitter searches by keyword
    When I search for "cat"
    Then I should see "Cat sitting for Mowgli"
    And I should not see "Dog walking downtown"

  Scenario: Search with no results
    When I search for "parrot"
    Then I should see "No care requests match parrot"

  Scenario: Search respects visibility
    Given "mowgli_mom" has a friends-only post "Cat care for friends"
    And I am not their friend
    When I search for "cat"
    Then I should not see "Cat care for friends"
