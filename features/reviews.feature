Feature: Reviews

  Background:
    Given "mowgli_mom" has a settled booking with "sam_sits"
    And I am logged in as "mowgli_mom"

  Scenario: Owner reviews a settled booking
    When I give "sam_sits" 5 stars with the review "Great with Mowgli"
    Then their sitter profile should show "Great with Mowgli"
    And their average rating should be updated

  Scenario: Ratings show on offers for a later post
    Given "sam_sits" has an average rating of 4.5 from 2 reviews
    And they offer on my new post "Holiday care"
    When I view the offers on "Holiday care"
    Then I should see "sam_sits, 4.5 stars (2 reviews)"

  Scenario: Reviewing before settlement
    Given I have an unsettled booking with "lee_walks"
    When I try to review "lee_walks"
    Then I should see "You can review once payment is settled"
