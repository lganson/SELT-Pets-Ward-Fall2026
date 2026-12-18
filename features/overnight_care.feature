Feature: Overnight stays

  Background:
    Given today is "2026-12-01"
    And I am logged in as "mowgli_mom"
    And I have a post "Weekend care" from "2026-12-20" to "2026-12-22"

  Scenario: Owner adds overnight care
    When I add overnight care with the instructions "Guest bedroom with her favorite toy"
    Then the post page should show "Overnight: 2 nights"
    And the post page should show "Guest bedroom with her favorite toy"
    And overnight care should be listed separately from daytime tasks

  Scenario: Overnight on a single-day post
    Given I have a post "Day visit" from "2026-12-20" to "2026-12-20"
    When I add overnight care to "Day visit"
    Then I should see "Overnight care needs at least one night"
