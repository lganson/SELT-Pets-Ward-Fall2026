Feature: Edit and delete posts

  Scenario: Owner edits a post title
    Given I am logged in as "mowgli_mom"
    And I have a post titled "Weekend care"
    When I change the title to "Long weekend care"
    Then I should see "Long weekend care" under My Posts

  Scenario: Owner deletes a post
    Given I am logged in as "mowgli_mom"
    And I have a post titled "Weekend care"
    When I delete it and confirm
    Then I should not see "Weekend care" under My Posts

  # Issue #155: deleting a post with pending offers
  Scenario: Owner is warned before deleting
    Given I am logged in as "mowgli_mom"
    And I have a published post "Weekend care"
    And "sam_sits" has a pending offer on "Weekend care"
    When I view my post "Weekend care"
    Then the delete confirmation should say "Delete this post? 1 pending offer will be withdrawn."

  Scenario: Post with no offers
    Given I am logged in as "mowgli_mom"
    And I have a published post "Quiet weekend"
    When I view my post "Quiet weekend"
    Then the delete confirmation should say "Delete this post?"

  Scenario: Sitter sees the offer was withdrawn
    Given "mowgli_mom" has a published post "Weekend care"
    And "sam_sits" has a pending offer on "Weekend care"
    And "mowgli_mom" deleted "Weekend care"
    And I am logged in as "sam_sits" with a sitter profile
    When I follow "My Offers"
    Then I should see "Withdrawn: the owner deleted Weekend care"

  # Chris's review on !59: the sitter can clear a withdrawn offer from My Offers
  Scenario: Sitter dismisses a withdrawn offer
    Given "mowgli_mom" has a published post "Weekend care"
    And "sam_sits" has a pending offer on "Weekend care"
    And "mowgli_mom" deleted "Weekend care"
    And I am logged in as "sam_sits" with a sitter profile
    When I follow "My Offers"
    And I dismiss the withdrawn offer for "Weekend care"
    Then I should see "Offer dismissed"
    And I should not see "Withdrawn: the owner deleted Weekend care"

  # Chris's review on !59: deleting a booked post would erase the sitter's booking
  Scenario: Owner can't delete a booked post
    Given "mowgli_mom" has a booked post "Weekend care" with "sam_sits" as the sitter
    And I am logged in as "mowgli_mom"
    When I view my post "Weekend care"
    Then I should see "This post is booked, so it can't be deleted"
    And I should not see "Delete post"

  Scenario: Another user tries to edit my post
    Given "mowgli_mom" has a post "Weekend care"
    And I am logged in as "sam_sits"
    When I visit the edit page for the post "Weekend care"
    Then I should see "Post not found"

  # Issue #99: adding a care task on Edit Post keeps the post's unsaved changes
  Scenario: Owner adds a care task while editing a post
    Given I am logged in as "mowgli_mom"
    And I have a post "Weekend care"
    And I am editing "Weekend care"
    When I type the title "Holiday care"
    And I add the care task "Feed" from the post form
    Then the post form should still show the title "Holiday care"
    And the care task "Feed" should be listed

  Scenario: Owner edits a care task while editing a post
    Given I am logged in as "mowgli_mom"
    And I have a post "Weekend care" with the care task "Feed"
    And I am editing "Weekend care"
    When I type the title "Holiday care"
    And I rename the care task "Feed" to "Feed twice"
    Then the post form should still show the title "Holiday care"
    And the care task "Feed twice" should be listed

  Scenario: Owner removes a care task while editing a post
    Given I am logged in as "mowgli_mom"
    And I have a post "Weekend care" with the care task "Feed"
    And I am editing "Weekend care"
    When I type the title "Holiday care"
    And I remove the care task "Feed" from the post
    Then the post form should still show the title "Holiday care"
    And the care task "Feed" should not be listed

  Scenario: Owner leaves without saving
    Given I am logged in as "mowgli_mom"
    And I have a post "Weekend care"
    And I am editing "Weekend care"
    When I type the title "Holiday care"
    And I leave the page without saving
    Then my post should still be called "Weekend care"
