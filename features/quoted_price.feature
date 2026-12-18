Feature: Quoted price

  Background:
    Given today is "2026-12-01"
    And I am logged in as "mowgli_mom"
    And I have a post "Weekend care" from "2026-12-20" to "2026-12-22"

  Scenario: Owner quotes a total price
    When I set the quoted price of "Weekend care" to 120 dollars total
    Then the post page should show "$120 total"

  Scenario: Owner quotes a per-day price
    When I set the quoted price of "Weekend care" to 40 dollars per day
    Then the post page should show "$40/day ($120 total)"

  Scenario: Owner quotes a price on a new post
    When I create a post "Holiday care" from "2026-12-20" to "2026-12-22" quoting 40 dollars per day
    Then the post page should show "$40/day ($120 total)"

  Scenario: Negative price
    When I set the quoted price of "Weekend care" to -5 dollars
    Then I should see "Price must be greater than 0"
