Feature: Friends

  Scenario: Two users become friends
    Given I am logged in as "mowgli_mom"
    When I send a friend request to "sam_sits"
    And "sam_sits" accepts it
    Then "sam_sits" should appear on my Friends page
    And "mowgli_mom" should appear on their Friends page

  Scenario: User removes a friend
    Given "mowgli_mom" and "sam_sits" are friends
    And I am logged in as "mowgli_mom"
    When I remove "sam_sits" as a friend
    Then "sam_sits" should not appear on my Friends page

  Scenario: Duplicate friend request
    Given I am logged in as "mowgli_mom"
    And I have a pending friend request to "sam_sits"
    When I visit their profile
    Then I should see "Request sent" instead of "Add friend"
