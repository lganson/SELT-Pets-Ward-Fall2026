Feature: Agreed price

  Background:
    Given "mowgli_mom" has a published post "Weekend care" quoted at 120 dollars total

  Scenario: Sitter accepts the quoted price
    Given "sam_sits" offers to do it at the quoted price
    And I am logged in as "mowgli_mom"
    When I accept their offer
    Then the booking should show "Quoted $120 · Agreed $120"

  Scenario: Sitter proposes a different price and the owner accepts
    Given "sam_sits" offers to do it for 100 dollars
    And I am logged in as "mowgli_mom"
    When I accept their offer
    Then the booking should show "Quoted $120 · Agreed $100"
