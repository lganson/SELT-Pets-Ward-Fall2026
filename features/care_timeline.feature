Feature: Care timeline
  As a pet owner,
  I want to see each care task the sitter recorded and when,
  So that I know my pet was cared for as I asked.

  Background:
    Given "mowgli_mom" has a booked post "Weekend care" with "sam_sits" as the sitter
    And it has the task "Feed" 2 times per day

  Scenario: Owner sees the day's completed tasks
    Given "sam_sits" logged "Feed" at "2026-12-20 08:00" with the note "Ate everything"
    And I am logged in as "mowgli_mom"
    When I view the timeline for "Weekend care"
    Then I should see "Dec 20, 8:00 AM: Feed by sam_sits"
    And I should see "Ate everything"
    And I should see "Feed 1 of 2 done on Dec 20"

  Scenario: Recorded times show in Central time
    Given "sam_sits" logged "Feed" at "2026-12-20 18:30" Central time with the note "Evening meal"
    And I am logged in as "mowgli_mom"
    When I view the timeline for "Weekend care"
    Then I should see "Dec 20, 6:30 PM: Feed by sam_sits"
    And I should see "Feed 1 of 2 done on Dec 20"

  Scenario: Another user tries to view the timeline
    Given I am logged in as "lee_walks"
    When I visit the timeline for "Weekend care"
    Then I should see "Post not found"
