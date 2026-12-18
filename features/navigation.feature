Feature: Reach every page by clicking
  As a user,
  I want links to my posts and profiles,
  So that I can use them without typing a URL.

  Scenario: Owner opens a post from My Posts
    Given I am logged in with an owner profile
    And I have a private post "Weekend care"
    When I follow "My Posts"
    And I follow "Weekend care"
    Then I should be on the page for post "Weekend care"

  Scenario: Owner starts a new post from My Posts
    Given I am logged in with an owner profile
    When I follow "My Posts"
    And I follow "New post"
    Then I should see "New Post"

  Scenario: Sitter adds an owner profile from My Profile
    Given I am logged in with only a sitter profile
    When I follow "My Profile"
    And I follow "Set up an owner profile"
    And I follow "Create Owner Profile"
    Then I should see "Owner profile created"

  Scenario: Owner adds a sitter profile from My Profile
    Given I am logged in with an owner profile
    When I follow "My Profile"
    And I follow "Set up a sitter profile"
    Then I should see "Create Sitter Profile"

  Scenario: Sitter-only accounts have no My Posts link
    Given I am logged in with only a sitter profile
    Then the banner should not have a "My Posts" link

  Scenario Outline: Main pages show the full nav bar
    Given I am logged in as "mowgli_mom" with both profiles
    When I visit the <page> page
    Then I should see links to Browse, My Pets, My Posts, My Offers, My Bookings, Profile and Log out

    Examples:
      | page        |
      | Browse      |
      | My Pets     |
      | My Posts    |
      | My Bookings |
      | Profile     |

  Scenario: Logged-out visitor sees a short nav bar
    Given I am not logged in
    When I visit the home page
    Then I should see "Log in" and "Sign up"
    And I should not see "My Pets"

