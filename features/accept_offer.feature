Feature: Accept an offer

  Scenario: Owner accepts one of two offers
    Given I am logged in as "mowgli_mom"
    And my post "Weekend care" has offers from "sam_sits" and "lee_walks"
    When I accept the offer from "sam_sits"
    Then the post should be "Booked"
    And the offer from "lee_walks" should be "Declined"
    And "Weekend care" should no longer take offers

  # Issue #110: a booked post already has its sitter.
  Scenario: A booked post leaves Browse
    Given I am logged in as "mowgli_mom"
    And my post "Weekend care" has an accepted offer
    Then "Weekend care" should not appear on the Browse page

  Scenario: Owner declines an offer
    Given I am logged in as "mowgli_mom"
    And my post "Weekend care" has an offer from "sam_sits"
    When I decline the offer from "sam_sits"
    Then the offer should be "Declined"
    And the post should still be open

  Scenario: Non-owner tries to accept an offer
    Given I am logged in as "lee_walks"
    When I try to accept an offer on "Weekend care"
    Then I should see "Only the post's owner can accept offers"

  # Uses the Unpublish button from #26. The rule itself is covered in spec/models/post_spec.rb.
  Scenario: Owner tries to unpublish a booked post
    Given I am logged in as "mowgli_mom"
    And my post "Weekend care" has an accepted offer
    When I press "Unpublish"
    Then I should see "A booked post can't be unpublished"
