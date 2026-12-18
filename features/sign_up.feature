Feature: Sign up

  Scenario: Sign up as a pet owner
    Given I am on the sign up page
    When I sign up with name "Ava", email "ava@example.com", and a matching password
    And I choose "Pet owner"
    Then I should be on my account page
    And I should see "Welcome to Pets-Ward"
    And I should have a pet owner profile
    And I should not have a caretaker profile

  Scenario: Sign up as both owner and caretaker
    Given I am on the sign up page
    When I sign up with valid details
    And I choose "Pet owner" and "Pet caretaker"
    Then I should have a pet owner profile
    And I should have a caretaker profile

  Scenario: No role chosen
    Given I am on the sign up page
    When I sign up with valid details and choose no role
    Then I should see "Choose at least one: pet owner or pet caretaker"
    And no new account should be created

  Scenario: Email already in use
    Given a user exists with email "ava@example.com"
    When I sign up with email "ava@example.com"
    Then I should see "Email has already been taken"
    And no new account should be created

  Scenario: Password confirmation does not match
    Given I am on the sign up page
    When I sign up with a password confirmation that does not match
    Then I should see "Password confirmation doesn't match Password"
