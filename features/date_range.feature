Feature: Care date range

  Background:
    Given I am logged in as "mowgli_mom"
    And today is "2026-12-15"

  Scenario: Owner sets a three-day range
    When I create a post from "2026-12-20" to "2026-12-22"
    Then the post should show "Dec 20 - Dec 22 (3 days)"

  Scenario: End date before start date
    When I create a post from "2026-12-22" to "2026-12-20"
    Then I should see "End date must be on or after the start date"

  Scenario: Post starting today is accepted in the evening
    Given it is "2026-12-20 19:00" Central time
    When I create a post from "2026-12-20" to "2026-12-22"
    Then the post should show "Dec 20 - Dec 22 (3 days)"

  Scenario: Post starting yesterday is still refused
    Given it is "2026-12-20 19:00" Central time
    When I create a post from "2026-12-19" to "2026-12-22"
    Then I should see "Start date can't be in the past"

  Scenario: Start date in the past
    When I create a post from "2026-12-10" to "2026-12-12"
    Then I should see "Start date can't be in the past"
