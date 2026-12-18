Feature: Post instructions

  Background:
    Given I am logged in as "mowgli_mom"
    And I own a pet "Mowgli" with care notes "Allergic to chicken"
    And I have a post "Weekend care" for "Mowgli"

  Scenario: Instructions and pet notes appear on the post
    When I add the instructions "Spare key is under the mat" to "Weekend care"
    Then the post page should show "Spare key is under the mat"
    And the post page should show "Allergic to chicken"

  Scenario: Instructions over the length limit
    When I enter instructions longer than 2,000 characters
    Then I should see "Instructions are too long"