Feature: Post visibility

  Scenario: Friend sees a friends-only post
    Given "mowgli_mom" has a friends-only post "Weekend care"
    And I am logged in as "sam_sits", their friend
    When I visit the Browse page
    Then I should see "Weekend care"

  Scenario: Booked sitter keeps access
    Given "mowgli_mom" has a friends-only post "Weekend care"
    And "lee_walks" is the booked sitter but not their friend
    When "lee_walks" visits that post's page
    Then they should see "Weekend care"

  Scenario: Stranger opens a friends-only post by URL
    Given "mowgli_mom" has a friends-only post "Weekend care"
    And I am logged in as "lee_walks", not their friend
    When I visit that post's page
    Then I should see "Post not found"