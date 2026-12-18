Feature: Filter care requests

  Background:
    Given I am logged in as "sam_sits" with a sitter profile
    And these published posts exist:
      | title            | service  | place         | start      | end        | price |
      | Weekend walks    | Walking  | Owner's home  | 2026-12-20 | 2026-12-21 | 60    |
      | Holiday boarding | Boarding | Boarding site | 2026-12-24 | 2026-12-28 | 300   |
      | Cat sitting      | Sitting  | Sitter's home | 2026-12-20 | 2026-12-22 | 120   |

  Scenario: Filter by service type
    When I filter by service "Walking"
    Then I should see "Weekend walks"
    And I should not see "Holiday boarding" or "Cat sitting"

  Scenario: Combine filters
    When I filter by dates "2026-12-20" to "2026-12-22" and max price 150
    Then I should see "Weekend walks"
    And I should see "Cat sitting"
    And I should not see "Holiday boarding"

  Scenario: Filters with no matches
    When I filter by service "Grooming"
    Then I should see "No care requests match these filters"
    And I should see "Clear filters"
