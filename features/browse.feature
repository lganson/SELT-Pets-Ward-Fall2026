Feature: Browse requests

  Background:
    Given I am logged in as "sam_sits" with a sitter profile
    And today is "2026-12-15"

  Scenario: Sitter sees open requests
    Given there are 3 published posts with future dates
    When I visit the Browse page
    Then I should see 3 cards with title, service type, dates, place, pets and quoted price

  Scenario: Past and private posts are hidden
    Given there is a private post "Draft"
    And there is a published post "Old" that ended yesterday
    When I visit the Browse page
    Then I should not see "Draft" or "Old"
