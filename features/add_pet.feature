Feature: Add a pet

  Scenario: Owner adds a cat
    Given I am logged in with an owner profile
    When I add a pet named "Mowgli" with species "Cat"
    Then I should see "Mowgli" on My Pets

  Scenario: Pet without a name
    Given I am logged in with an owner profile
    When I add a pet with species "Cat" and no name
    Then I should see "Name can't be blank"
