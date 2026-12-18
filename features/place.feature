Feature: Care place

  Background:
    Given I am logged in as "mowgli_mom"

  Scenario: Owner picks their own home
    When I create a post with place "Owner's home"
    Then the post should show "Place: Owner's home"

  Scenario: Owner picks a boarding site
    When I create a post with place "Boarding site", name "Happy Paws" and address "123 Main St"
    Then the post should show "Place: Happy Paws, 123 Main St"

  Scenario: Boarding site without an address
    When I create a post with place "Boarding site" and no address
    Then I should see "Boarding site needs a name and address"
