# Feature: Condensed Views, Advanced Filtering & Low-Latency Navigation

---

## User Story 1: Fast, Filterable Condensed Views & Sub-Second Navigation

**As a user browsing Pets-Ward on desktop or mobile,**  
**I want condensed, filterable search views that load without noticeable delay,**  
**So that I can quickly navigate care requests and pet services without frustrating wait times.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "6. Website Organization: a. There should be condensed and searchable, filterable views. b. The website should be easily navigable. c. There should be non-noticeable delay in accessing pages of website." — *Project Deliverables-Final.pdf, Req 6a, 6b, 6c*

### Acceptance criteria

```gherkin
Feature: Fast Condensed Filterable Views

  Scenario: Filtering across multiple criteria in a condensed layout (Happy Path)
    Given 50 active care posts exist in the database
    When I visit the condensed browse view
    And I filter by:
      | Minimum Rate | $20/hr      |
      | Services     | Dog Walking |
      | Care Type    | Overnight   |
    Then the feed should instantly update via Turbo Frames without full page reload
    And the total response time should be under 500 milliseconds
    And results should show condensed card snippets with essential badges

  Scenario: Responsive mobile navigation bar (Happy Path)
    Given I view the website on a mobile viewport
    When I tap the navigation menu
    Then clear direct links to Dashboard, My Pets, Post Care, Sitter Browse, and AI Tips should be easily accessible
```

### Test that proves this story is done
- **Cucumber:** `features/condensed_views.feature`
- **RSpec:** `spec/requests/browse_spec.rb`, `spec/system/navigation_spec.rb`
- **Seams, doubles, fixtures needed:** Database index assertions; benchmark/performance assertions in request specs.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Optimize database queries with `.includes(:pets, :care_tasks)` to eliminate N+1 queries
- [ ] #TBD: Build responsive, condensed card partials with Hotwire Turbo Frames
- [ ] #TBD: Run performance benchmarks verifying page load latency < 500ms

/label ~"User Story" ~"Sprint 5" ~"UI/UX"
