# Feature: External Pet API Integration & Expansions

---

## User Story 1: External API for Live Pet Events & Items

**As a pet owner or community member,**  
**I want to discover live local pet events, pet adoption listings, or pet items via external API feeds,**  
**So that Pets-Ward serves as a complete ecosystem for pet well-being.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "11. Additional Expansion: c. Use an API for users to search for live pet events, pet images, pet adoption, or pet items. a. Allow users to share pet profiles for management. b. Allow users to include an image in posts." — *Project Deliverables-Final.pdf, Req 11a, 11b, 11c*

### Acceptance criteria

```gherkin
Feature: External Pet API Data

  Scenario: User browses external pet adoption / event listings (Happy Path)
    Given I navigate to the "Community & Pet Events" tab
    When the page queries the external pet data API
    Then I should see external listings for upcoming local pet events and adoptable pets
    And external images and event details should be presented within on-brand templates

  Scenario: External API network failure falls back gracefully (Sad Path)
    Given the external Pet Events API endpoint times out
    When I visit the Pet Events tab
    Then cached community events should be displayed
    And a non-intrusive alert should notify "Live feed updates are temporarily delayed"
```

### Test that proves this story is done
- **Cucumber:** `features/external_pet_api.feature`
- **RSpec:** `spec/services/pet_api_client_spec.rb`, `spec/requests/external_events_spec.rb`
- **Seams, doubles, fixtures needed:** WebMock stubbing for external API calls; VCR cassettes.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Build `PetApiClient` service object with caching via Rails.cache
- [ ] #TBD: Create event cards view matching Pets-Ward design templates
- [ ] #TBD: Support co-ownership of pet profiles (Deliverable 11a) via pet co-owners join table

/label ~"User Story" ~"Sprint 5" ~"Expansions"
