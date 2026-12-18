Feature: Private post

  Scenario: Owner drafts a post for two pets
    Given I am logged in as "mowgli_mom"
    And I own pets "Mowgli" and "Baloo"
    When I create a post titled "Weekend care" for both pets
    Then I should see "Weekend care" under My Posts marked "Private"

  Scenario: Post with no pets
    Given I am logged in as "mowgli_mom"
    When I create a post titled "Weekend care" with no pets selected
    Then I should see "Choose at least one pet"

  Scenario: Another user opens my private post
    Given "mowgli_mom" has a private post "Weekend care"
    And I am logged in as "sam_sits"
    When I visit that post's page
    Then I should see "Post not found"