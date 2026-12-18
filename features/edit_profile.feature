Feature: Edit User Profile and Account Settings
  As a registered user
  I want to edit my account details (email, password, name, phone, privacy level)
  So that I can keep my information up to date securely

  Background:
    Given I am a registered user "alex@example.com" with password "SecurePass123!"
    And I log in with email "alex@example.com" and password "SecurePass123!"

  Scenario: Successfully update personal information and privacy level
    Given I am on my account page
    When I follow "Edit Profile"
    And I fill in the edit form with:
      | First name       | Alexander      |
      | Last name        | Hamilton       |
      | Phone number     | 555-0199       |
      | Privacy level    | Strict         |
      | Current password | SecurePass123! |
    And I submit the edit form
    Then I should be on my account page
    And I should see "Account updated successfully"
    And I should see "Alexander"
    And I should see "Hamilton"
    And I should see "555-0199"

  Scenario: Successfully change password by entering new password twice
    Given I am on my edit account page
    When I fill in the edit form with:
      | New password          | BrandNewPass456! |
      | Password confirmation | BrandNewPass456! |
      | Current password      | SecurePass123!   |
    And I submit the edit form
    Then I should be on my account page
    And I should see "Account updated successfully"
    When I follow "Log out"
    And I log in with email "alex@example.com" and password "BrandNewPass456!"
    Then I should see "Logged in as Alex"

  Scenario: Updating account fails without entering current password
    Given I am on my edit account page
    When I fill in the edit form with:
      | First name       | ChangedName    |
      | Current password |                |
    And I submit the edit form
    Then I should see "Current password can't be blank"
    And my first name should still be "Alex"

  Scenario: Updating account fails with incorrect current password
    Given I am on my edit account page
    When I fill in the edit form with:
      | First name       | ChangedName    |
      | Current password | WrongPassword! |
    And I submit the edit form
    Then I should see "Current password is incorrect"
    And my first name should still be "Alex"

  Scenario: Password change fails when password confirmation does not match
    Given I am on my edit account page
    When I fill in the edit form with:
      | New password          | BrandNewPass456! |
      | Password confirmation | MismatchedPass!  |
      | Current password      | SecurePass123!   |
    And I submit the edit form
    Then I should see "Password confirmation doesn't match Password"

  Scenario: User cannot edit another user's profile
    Given another user exists with email "other@example.com"
    When I try to visit the edit page for "other@example.com"
    Then I should be redirected to my account page
    And I should see "You are not authorized to edit other accounts."
