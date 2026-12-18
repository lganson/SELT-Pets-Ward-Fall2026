# Feature: Service Search & Sitter Filtering

---

## User Story 1: Filter Care Requests by Service Type & Comfort

**As a pet sitter,**  
**I want to filter available jobs by the specific services required (e.g. walking, feeding, quality time, overnight),**  
**So that I only see jobs matching the services I am comfortable and available to provide.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "4. Pet Services: c. Posts/pet services should be searchable." — *Project Deliverables-Final.pdf, Req 4c*  
> "Pet sitters should be able to filter jobs by what services they're comfortable providing." — *project_planning.md*

### Acceptance criteria

```gherkin
Feature: Filter Posts by Services

  Scenario: Sitter filters feed to show only Dog Walking requests (Happy Path)
    Given open posts exist with services "Dog Walking", "Overnight Stay", and "Cat Grooming"
    When I filter the care feed by service type "Dog Walking"
    Then I should see the "Dog Walking" post
    And the "Cat Grooming" and "Overnight Stay" posts should be filtered out

  Scenario: Search with no matching services displays helpful message (Sad Path)
    When I search for service type "Exotic Reptile Care"
    Then I should see a message "No active care requests found for this service"
    And I should see an option to clear my filters
```

### Test that proves this story is done
- **Cucumber:** `features/service_filtering.feature`, scenarios: "Sitter filters feed to show only Dog Walking requests", "Search with no matching services displays helpful message"
- **RSpec:** `spec/models/post_spec.rb` (scopes), `spec/requests/search_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for posts with diverse `CareTask` associations.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Implement ActiveRecord query scopes joining `care_tasks` on service_type
- [ ] #TBD: Build multi-select service filter bar using Turbo Frames for instant filtering
- [ ] #TBD: Write RSpec search query specs

/label ~"User Story" ~"Sprint 3" ~"Search"
