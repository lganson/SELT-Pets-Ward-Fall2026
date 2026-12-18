Feature: Record completed tasks
  As a booked sitter,
  I want to mark each care task as done when I do it,
  So that there's a record of the care I gave.

  Background:
    Given "mowgli_mom" has a booked post "Weekend care" from "2026-12-20" to "2026-12-22"
    And it has the task "Feed" 2 times per day
    And "sam_sits" is the booked sitter
    And I am logged in as "sam_sits"

  Scenario: Sitter logs a feeding
    Given the time is "2026-12-20 08:00"
    When I mark "Feed" as done with the note "Ate everything"
    Then I should see "Feed 1 of 2 done today"
    And the record should show the time "8:00 AM" and the note "Ate everything"

  Scenario: Task already done for the day
    Given the time is "2026-12-20 18:00"
    And I have logged "Feed" 2 times today
    When I try to mark "Feed" as done
    Then I should see "Feed is already done 2 of 2 times today"

  Scenario: Logging outside the booking dates
    Given the time is "2026-12-25 08:00"
    When I try to mark "Feed" as done
    Then I should see "This booking isn't active today"
