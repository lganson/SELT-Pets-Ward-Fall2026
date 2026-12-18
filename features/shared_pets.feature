# Issue #49: an owner shares a pet's profile so a partner or family member can help manage it.
Feature: Shared pet profiles

  Background:
    Given "mowgli_mom" owns a pet named "Mowgli"

  Scenario: Owner shares a pet
    Given I am logged in as "mowgli_mom"
    When I share "Mowgli" with "sam_sits"
    And "sam_sits" accepts
    Then "Mowgli" should appear on their My Pets page as "Shared"

  Scenario: Co-manager updates care notes
    Given "Mowgli" is shared with "sam_sits"
    And I am logged in as "sam_sits"
    When I change her care notes to "Allergic to chicken"
    Then I should see "Allergic to chicken" on her page

  Scenario: Co-manager tries to remove the pet
    Given "Mowgli" is shared with "sam_sits"
    And I am logged in as "sam_sits"
    When I try to remove "Mowgli"
    Then I should see "Only the owner can remove this pet"
