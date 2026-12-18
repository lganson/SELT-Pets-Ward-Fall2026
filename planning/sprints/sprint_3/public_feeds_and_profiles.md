# Feature: Public Feeds & User Profiles

---

## User Story 1: Public Care Request Feed

**As a pet sitter looking for jobs,**  
**I want to browse a public feed of open pet care requests,**  
**So that I can discover opportunities that match my schedule and capabilities.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "Sprint 3 (Nov 16 to Nov 20) — Posts and profiles visible to other users; one service answerable end to end." — *One-PageSummary-Final.pdf*  
> "4. Pet Services: a. Posts should have types relevant to user needs of pet services. b. Posts should contain relevant information to the pet service." — *Project Deliverables-Final.pdf, Req 4a, 4b*

### Acceptance criteria

```gherkin
Feature: Public Feed of Care Requests

  Scenario: Pet sitter views open public posts (Happy Path)
    Given there are published public care requests for "Weekend Dog Sitting" and "Cat Feeding Drop-In"
    When I visit the public care requests feed
    Then I should see summary cards for both requests displaying:
      | Pet Names     | Mowgli (Dog)         |
      | Date Range    | Nov 20 - Nov 23      |
      | Services      | Walking, Feeding     |
      | Quoted Price  | $150                 |
    And clicking a card should take me to the full post details page

  Scenario: Private posts do not appear on the public feed (Sad Path)
    Given an owner has a post marked as "Private"
    When any user visits the public feed
    Then the private post should not appear in the results list
```

### Test that proves this story is done
- **Cucumber:** `features/public_feed.feature`, scenarios: "Pet sitter views open public posts", "Private posts do not appear on the public feed"
- **RSpec:** `spec/requests/feed_spec.rb`, `spec/models/post_spec.rb`
- **Seams, doubles, fixtures needed:** FactoryBot fixtures for published vs draft/private posts.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create public feed route and controller action with `Post.published.public_visibility` scope
- [ ] #TBD: Build responsive post card UI using Hotwire Turbo Frames
- [ ] #TBD: Ensure private and draft posts are strictly excluded from public queries

/label ~"User Story" ~"Sprint 3" ~"Discovery"

---

## User Story 2: Pet Sitter and Pet Owner Public Profiles

**As a pet owner or sitter,**  
**I want to view public profile pages for other users displaying their bio, experience, and service preferences,**  
**So that I can evaluate whether someone is a trustworthy fit for pet care.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "Sprint 3 — Posts and profiles visible to other users..." — *One-PageSummary-Final.pdf*  
> "Pet Sitters have the ability to show their availability, preferences, ratings, and any other helpful information." — *project_planning.md*

### Acceptance criteria

```gherkin
Feature: Public Profiles

  Scenario: Viewing a pet sitter's public profile (Happy Path)
    Given a pet sitter "taylor@example.com" with bio "Experienced vet tech", services "Dog Walking, Overnight", and hourly rate "$25/hr"
    When I visit Taylor's public profile page
    Then I should see Taylor's bio, services offered, and rate
    And I should see a button to contact or invite Taylor to a care request

  Scenario: Sitter profile hides private account details (Sad Path)
    Given I view Taylor's public profile
    Then Taylor's private password hash, internal billing info, and private user notes should never be rendered
```

### Test that proves this story is done
- **Cucumber:** `features/public_profiles.feature`, scenarios: "Viewing a pet sitter's public profile", "Sitter profile hides private account details"
- **RSpec:** `spec/requests/profiles_spec.rb`, `spec/models/pet_sitter_profile_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for users with public sitter and owner profiles.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create public profile routes `/profiles/:id` or `/sitters/:id`
- [ ] #TBD: Render sitter stats, availability highlights, and verified bio
- [ ] #TBD: Add Pundit policies preventing exposure of private contact data to unverified users

/label ~"User Story" ~"Sprint 3" ~"Profiles"
