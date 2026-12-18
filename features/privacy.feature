Feature: Personal detail privacy

  Scenario: User makes their phone number public
    Given I am logged in as "mowgli_mom"
    When I set my phone number to "Public"
    And "sam_sits" views my profile
    Then he should see my phone number

  Scenario: Private address stays hidden
    Given "mowgli_mom" has a private address
    When "sam_sits" views her profile
    Then he should not see her address

  Scenario: New details default to private
    Given "mowgli_mom" adds a phone number without choosing a setting
    When "sam_sits" views her profile
    Then he should not see her phone number

  # Issue #156: each contact detail follows its own setting, even on a public account,
  # and Friends only now means friends can see it.
  Scenario: Private email stays hidden on a public account
    Given "mowgli_mom" has a public account
    And "mowgli_mom" set her email privacy to "Private"
    And I am logged in as "sam_sits"
    When I open the profile of "mowgli_mom"
    Then I should not see her email

  Scenario: Friend sees a friends-only email
    Given "mowgli_mom" has a public account
    And "mowgli_mom" set her email privacy to "Friends only"
    And "sam_sits" is her friend
    And I am logged in as "sam_sits"
    When I open the profile of "mowgli_mom"
    Then I should see her email

  Scenario: Non-friend doesn't see a friends-only email
    Given "mowgli_mom" has a public account
    And "mowgli_mom" set her email privacy to "Friends only"
    And I am logged in as "pat_walks", who is not her friend
    When I open the profile of "mowgli_mom"
    Then I should not see her email
