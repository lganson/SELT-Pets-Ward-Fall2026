Feature: Service type

  Background:
    Given I am logged in as "mowgli_mom"

  Scenario: Owner tags a walking request
    When I create a post with service type "Walking"
    Then the post should show "Walking"

  Scenario: Post without a service type
    When I create a post with no service type
    Then I should see "Service type can't be blank"
