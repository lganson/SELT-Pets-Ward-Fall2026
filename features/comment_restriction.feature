Feature: Comment restriction

  Background:
    Given "mowgli_mom" has a published post "Weekend care"

  Scenario: Friends-only comments
    Given "Weekend care" allows comments from friends only
    And I am logged in as "sam_sits", their friend
    When I view "Weekend care"
    Then I should see the comment box

  Scenario: Non-friend tries to comment
    Given "Weekend care" allows comments from friends only
    And I am logged in as "lee_walks", not their friend
    When I view "Weekend care"
    Then I should see "Only the owner's friends can comment"

  Scenario: Comments turned off
    Given "Weekend care" has comments turned off
    And I am logged in as "sam_sits", their friend
    When I view "Weekend care"
    Then I should see "Comments are turned off for this post"
