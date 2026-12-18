Feature: Business name on a sitter profile
  As a boarding facility or pet care business,
  I want my sitter profile to show my business name,
  So that owners recognize who they are booking with.

  Scenario: Business sets up a sitter profile with a business name
    Given I am logged in as "happy_paws" with no profiles
    When I create a sitter profile with the business name "Happy Paws Boarding"
    Then I should see "Sitter profile created"
    And my profile should show "Happy Paws Boarding"

  Scenario: Other users see the business name
    Given "happy_paws" has a sitter profile with the business name "Happy Paws Boarding"
    And I am logged in as "mowgli_mom"
    When I visit the profile for "happy_paws"
    Then I should see "Happy Paws Boarding"

  Scenario: Individual sitter leaves the business name blank
    Given I am logged in as "sam_sits" with no profiles
    When I create a sitter profile without a business name
    Then I should see "Sitter profile created"