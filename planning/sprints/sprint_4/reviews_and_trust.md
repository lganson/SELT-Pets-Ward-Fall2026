# Feature: Reviews, Ratings & Caretaker Suitability

---

## User Story 1: Post-Booking Reviews & Sitter Ratings

**As a pet owner who completed a booking,**  
**I want to rate and review the pet sitter's care,**  
**So that other pet owners can evaluate their suitability for future care requests.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "10. Completion and Trust: c. A completed booking should be reviewable, and reviews should inform which caretakers are suitable for a later post." — *Project Deliverables-Final.pdf, Req 10c*

### Acceptance criteria

```gherkin
Feature: Post-Booking Reviews and Ratings

  Scenario: Owner reviews a sitter after settled booking (Happy Path)
    Given a booking between owner "Alice" and sitter "Sam" with status "settled"
    When Alice visits the booking review page
    And Alice submits a rating of "5" stars with comment "Sam was amazing with Mowgli! Kept me updated throughout."
    Then the review should be saved and linked to the booking
    And Sam's public profile should display the new 5-star review
    And Sam's average star rating should be recalculated

  Scenario: Attempting to review an unfinished booking (Sad Path)
    Given a booking that is currently "in_progress"
    When Alice attempts to access the review submission form
    Then Alice should see "Reviews can only be submitted after the booking is completed and settled"
    And review submission should be disabled
```

### Test that proves this story is done
- **Cucumber:** `features/reviews.feature`, scenarios: "Owner reviews a sitter after settled booking", "Attempting to review an unfinished booking"
- **RSpec:** `spec/models/review_spec.rb`, `spec/requests/reviews_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for settled bookings and reviews; aggregate rating calculation specs.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create `reviews` table (`booking_id`, `reviewer_id`, `reviewee_id`, `rating`, `comment`)
- [ ] #TBD: Enforce database constraint preventing duplicate reviews per booking
- [ ] #TBD: Render reviews and aggregate star ratings on Sitter Public Profile

/label ~"User Story" ~"Sprint 4" ~"Trust"
