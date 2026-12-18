Feature: Remember me

  Background:
    Given I am a registered user "mowgli_mom"

  Scenario: Remembered user returns a week later
    Given I logged in with "Remember me" checked
    When I close the browser and return 7 days later
    Then I should still be logged in

  Scenario: User who didn't choose Remember me
    Given I logged in without "Remember me" checked
    When I close the browser and return
    Then I should not be logged in

  Scenario: Remembered session expires
    Given I logged in with "Remember me" checked
    When I return 15 days later and visit My Account
    Then I should be on the login page
    And I should see "Your session has expired"
