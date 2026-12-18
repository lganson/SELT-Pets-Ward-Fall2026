Feature: Post cards and action buttons

  Background:
    Given I am logged in as "mowgli_mom"
    And I have a post "Weekend care" for my pet "Mowgli"

  Scenario: My Posts shows each post as a card
    When I go to My Posts
    Then "Weekend care" should be in a card with its dates, service type, place and pets

  Scenario: Post page actions are buttons
    When I open "Weekend care" from My Posts
    Then "Back to My Posts", "Edit post" and "Delete post" should be buttons
