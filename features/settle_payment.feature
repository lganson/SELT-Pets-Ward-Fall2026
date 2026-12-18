Feature: Settle payment

  Background:
    Given today is "2026-12-15"
    And "mowgli_mom" has a booking for "Weekend care" from "2026-12-20" to "2026-12-22"
    And "sam_sits" is the sitter with an agreed price of 100 dollars
    And I am logged in as "mowgli_mom"

  Scenario: Owner settles a finished booking
    Given today is "2026-12-23"
    When I press "Settle payment"
    Then the booking should show "Settled: $100"
    And I should see a reference starting with "SIM-PAY-"
    And no real payment should be made

  Scenario: Stay's last day hasn't come yet
    Given today is "2026-12-21"
    When I view my post "Weekend care"
    Then I should see "You can settle from the stay's last day" instead of "Settle payment"

  Scenario: Stay has ended
    Given today is "2026-12-23"
    When I view my post "Weekend care"
    Then I should see "Settle payment"

  Scenario: Simulated payment fails
    Given today is "2026-12-23"
    And the payment gateway is down
    When I press "Settle payment"
    Then I should see "Payment couldn't be completed. Try again later"
    And the booking should not be settled

  Scenario: Stay ending today can be settled
    Given it is "2026-12-22 9:00" Central time
    When I press "Settle payment"
    Then the booking should show "Settled: $100"

  Scenario: Evening before the last day is still too early
    Given it is "2026-12-21 19:00" Central time
    When I view my post "Weekend care"
    Then I should see "You can settle from the stay's last day" instead of "Settle payment"
