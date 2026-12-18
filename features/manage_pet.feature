Feature: Manage a pet

  Scenario: Owner updates care notes
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I change her care notes to "Allergic to chicken"
    Then I should see "Allergic to chicken" on her page

  Scenario: Owner removes a pet
    Given I am logged in as "mowgli_mom"
    And I own a pet named "Mowgli"
    When I remove "Mowgli" and confirm
    Then I should not see "Mowgli" on My Pets

  Scenario: Another user tries to edit my pet
    Given "mowgli_mom" owns a pet named "Mowgli"
    And I am logged in as "sam_sits"
    When I visit the edit page for "Mowgli"
    Then I should see "You can only manage your own pets"
