Feature: Make an offer

  Scenario: Sitter offers on an open post
    Given I am logged in as "sam_sits" with a sitter profile
    And "mowgli_mom" has a published post "Weekend care"
    When I send an offer with the message "Happy to help!"
    Then I should see "Offer sent"
    And I should see the offer under My Offers as "Pending"

  Scenario: Sitter withdraws a pending offer
    Given I am logged in as "sam_sits" with a sitter profile
    And I have a pending offer on "Weekend care"
    When I withdraw it
    Then I should not see it under My Offers

  Scenario: Sitter withdraws a pending offer from the post
    Given I am logged in as "sam_sits" with a sitter profile
    And I have a pending offer on "Weekend care"
    When I withdraw it from the post
    Then I should see "Offer withdrawn"
    And I should see "Make an offer"

  Scenario: Owner tries to offer on their own post
    Given I am logged in as "mowgli_mom" with both profiles
    And I have a published post "Weekend care"
    When I view my post "Weekend care"
    Then I should not see "Make an offer"
