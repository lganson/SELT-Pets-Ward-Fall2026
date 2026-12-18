Feature: Owner and sitter profiles
  As a new user,
  I want to set up an owner profile, a sitter profile, or both,
  So that I can request care for my pets, offer care to other people's pets, or do both.

  Scenario: New user sets up an owner profile
    Given I am logged in as "mowgli_mom" with no profiles
    When I create an owner profile
    Then I should see "Owner profile created"
    And I should be able to visit My Pets

  Scenario: User adds a sitter profile to an owner account
    Given I am logged in with an owner profile
    When I create a sitter profile with a bio, the services I offer and my area
    Then my profile should show both "Owner" and "Sitter" tabs

  Scenario: User without an owner profile tries to post a request
    Given I am logged in with only a sitter profile
    When I visit the new post page
    Then I should see "Set up an owner profile to post care requests"