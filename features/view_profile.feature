Feature: View profiles

  Background:
    Given I am logged in as "mowgli_mom"

  Scenario: Owner checks a sitter's profile
    Given "sam_sits" has a sitter profile with the bio "Dog walker for 5 years"
    When I visit the profile for "sam_sits"
    Then I should see "Dog walker for 5 years"

  Scenario: Private details stay hidden on a public profile
    Given "sam_sits" has a public profile with a private phone number
    When I visit the profile for "sam_sits"
    Then I should not see their phone number