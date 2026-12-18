Feature: Log in and log out

  Scenario: User logs in and then logs out
    Given I am a registered user "mowgli_mom"
    When I log in with the correct password
    Then I should see "Logged in as mowgli_mom"
    When I follow "Log out"
    Then I should be on the home page
    And I should see "Log in"

  Scenario: Log in with a wrong password
    Given I am a registered user "mowgli_mom"
    When I log in with the password "wrong"
    Then I should see "Invalid email or password"
    And I should not be logged in
