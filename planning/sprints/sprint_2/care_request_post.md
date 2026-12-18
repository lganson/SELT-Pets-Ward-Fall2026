# Feature: Real Care Request Post (Span-of-Time & Location)

---

## User Story 1: Span-of-Time Care Request with Designated Location

**As a pet owner preparing for a vacation or trip,**  
**I want to create a care request post spanning a date range and specifying the care location,**  
**So that pet caretakers understand the exact timeframe and where care will take place.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "Sprint 2 (Nov 9 to Nov 13) — A post that is a real care request. Deployed to Heroku from this sprint on. HW6 due." — *One-PageSummary-Final.pdf*  
> "A post should be a request for care over a span of time, not an event at one moment." — *One-PageSummary-Final.pdf*  
> "8. Schedule and Place: a. A post should cover a date range, not a single date. b. A post should name a place: the owner's home, the caretaker's home, or a boarding site." — *Project Deliverables-Final.pdf, Req 8a, 8b*

### Acceptance criteria

```gherkin
Feature: Span-of-Time Post with Location

  Scenario: Owner creates a valid multi-day care request (Happy Path)
    Given I am logged in as owner "sarah@example.com"
    When I create a care request with:
      | Title      | 3-Day Vacation Sitting                  |
      | Start Date | 2026-11-20                              |
      | End Date   | 2026-11-23                              |
      | Place Type | Owner's Home                            |
      | Address    | 123 University Ave, Iowa City, IA 52242 |
    Then the post should be created successfully
    And it should display a duration of "3 days"
    And the location should show "Owner's Home (123 University Ave)"

  Scenario: End date is before start date (Sad Path)
    Given I am logged in as owner "sarah@example.com"
    When I attempt to create a care post with start date "2026-11-20" and end date "2026-11-18"
    Then I should see a validation error "End date must be after or equal to start date"
    And the post should not be saved

  Scenario: Post with caretaker's home selected as place
    Given I am logged in as owner "sarah@example.com"
    When I create a care request selecting place type "Caretaker's Home"
    Then the post should indicate boarding at the caretaker's residence
```

### Test that proves this story is done
- **Cucumber:** `features/care_request_post.feature`, scenarios: "Owner creates a valid multi-day care request", "End date is before start date", "Post with caretaker's home selected as place"
- **RSpec:** `spec/models/post_spec.rb`, `spec/requests/posts_spec.rb`
- **Seams, doubles, fixtures needed:** Date validation helpers; fixtures for posts with various `place_type` enums (`owners_home`, `caretakers_home`, `boarding_site`).

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Add `start_date`, `end_date`, `place_type`, and `place_details` columns to Posts table
- [ ] #TBD: Add model validation ensuring `end_date >= start_date` and valid `place_type`
- [ ] #TBD: Build date picker and place radio selector in post form UI
- [ ] #TBD: Write RSpec validation specs and Cucumber date-range scenarios

/label ~"User Story" ~"Sprint 2" ~"Care Request"

---

## User Story 2: Assign Multiple Pets to Single Care Request

**As a multi-pet owner,**  
**I want to select one or more of my registered pets to include in a single care post,**  
**So that a sitter can manage all my pets together under one coordinated booking.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "3. Post Creation: b. User should be allowed to assign one or more pets under their account to a post." — *Project Deliverables-Final.pdf, Req 3b*

### Acceptance criteria

```gherkin
Feature: Assign Multiple Pets to Care Request

  Scenario: Owner assigns multiple pets to a single care post (Happy Path)
    Given I am logged in as an owner with pets "Mowgli" (dog) and "Luna" (cat)
    When I create a care post for "Holiday Care"
    And I check both "Mowgli" and "Luna" in the pet selection list
    And I submit the post
    Then the care request should be associated with both "Mowgli" and "Luna"
    And viewers should see care profiles for both pets on the post page

  Scenario: Owner creates care post without assigning any pets (Sad Path)
    Given I am logged in as an owner with registered pets
    When I attempt to create a care post without checking any pet
    Then I should see an error "At least one pet must be assigned to this care request"
    And the post should not be saved
```

### Test that proves this story is done
- **Cucumber:** `features/post_pets.feature`, scenarios: "Owner assigns multiple pets to a single care post", "Owner creates care post without assigning any pets"
- **RSpec:** `spec/models/post_pet_spec.rb`, `spec/requests/posts_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for `PostPet` join table; FactoryBot setup for multi-pet users.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create `post_pets` join table migration with composite index
- [ ] #TBD: Configure `has_many :post_pets` and `has_many :pets, through: :post_pets` in Post model
- [ ] #TBD: Add multi-select checkbox UI for pets in the post creation form
- [ ] #TBD: Write validation spec enforcing minimum 1 pet per care request

/label ~"User Story" ~"Sprint 2" ~"Care Request"
