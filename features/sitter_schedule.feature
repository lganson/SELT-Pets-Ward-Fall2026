# Issue #115: pet sitters can view their overall schedule across accepted bookings.
Feature: Overall sitter calendar

  Background:
    Given I am logged in as "sam_sits" with a sitter profile
    And today is "2026-12-15"

  Scenario: Sitter views overall calendar with upcoming bookings
    Given I have accepted bookings for "Weekend care" from "2026-12-20" to "2026-12-21" and "Cat sitting" from "2026-12-21" to "2026-12-22"
    When I view my sitter schedule
    Then I should see my care calendar
    And "2026-12-21" should show scheduled visits for both "Weekend care" and "Cat sitting"

  Scenario: Sitter with no active bookings
    Given I have no accepted bookings
    When I view my sitter schedule
    Then I should see "You have no scheduled care bookings yet"
