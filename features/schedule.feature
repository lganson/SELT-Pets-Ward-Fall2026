# frozen_string_literal: true

Feature: Daily schedule

  Background:
    Given I am logged in as "sam_sits" with a sitter profile
    And today is "2026-12-15"

  Scenario: Three-day post shows each day
    Given a published post from "2026-12-20" to "2026-12-22" with "Feed" 2 times per day and "Walk" 1 time per day for 30 minutes
    When I view the post
    Then I should see 3 day rows
    And each day should show "3 visits, about 30 min"

  Scenario: Post with no tasks yet
    Given a published post with no care tasks
    When I view the post
    Then I should see "The owner hasn't added care tasks yet"
