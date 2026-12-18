Feature: Manage my profiles
  As a user with an owner or sitter profile,
  I want to keep my profiles up to date and step away from a role I no longer need,
  So that what other users see about me stays accurate.

  Scenario: Sitter updates their profile
    Given I am logged in as "sam_sits" with a sitter profile
    When I edit my sitter profile and change my area to "Coralville"
    Then I should see "Sitter profile updated"
    And my profile should show "Coralville"

  Scenario: User leaves their sitter profile
    Given I am logged in as "sam_sits" with both profiles
    When I leave my sitter profile and confirm
    Then I should see "Sitter profile removed"
    And my profile should not show a "Sitter" tab
    And I should still be able to visit My Pets

  Scenario: Leaving an owner profile warns about pets and posts
    Given I am logged in as "mowgli_mom" with an owner profile, 2 pets and 1 post
    When I choose to leave my owner profile
    Then I should see "This also deletes your 2 pets and 1 post"
    When I confirm
    Then I should see "Owner profile removed"