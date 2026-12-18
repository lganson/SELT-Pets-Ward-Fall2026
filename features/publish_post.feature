# Issue #26: Publish a post
Feature: Publish a post
  As a pet owner,
  I want to switch my post from private to published,
  So that sitters can find it.

  Background:
    Given I am logged in as "mowgli_mom"

  Scenario: Owner publishes a draft
    Given I have a private post "Weekend care"
    When I press "Publish"
    Then "Weekend care" should appear on the Browse page

  Scenario: Owner unpublishes an open post
    Given I have a published post "Weekend care" with no accepted offer
    When I press "Unpublish"
    Then "Weekend care" should not appear on the Browse page