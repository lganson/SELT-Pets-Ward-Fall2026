# Feature: End-to-End Booking Workflow (Single Service Answerable)

---

## User Story 1: Sitter Offers and Owner Accepts Single Service Booking

**As a pet owner and a pet sitter,**  
**I want the sitter to submit an offer on a care request and the owner to accept it,**  
**So that we can complete an answerable end-to-end booking for care services.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "Sprint 3 (Nov 16 to Nov 20) — ...one service answerable end to end. Oral exams this week." — *One-PageSummary-Final.pdf*  
> "9. Cost and Payment: b. An accepted offer should record the agreed price." — *Project Deliverables-Final.pdf, Req 9b*

### Acceptance criteria

```gherkin
Feature: End-to-End Booking Flow

  Scenario: Sitter submits offer and owner accepts booking (Happy Path)
    Given an open public care request for "Dog Walking" with quoted price "$60"
    And I am logged in as a qualified sitter "sitter@example.com"
    When I submit an offer with an proposed price of "$60" and message "I would love to walk Mowgli!"
    Then the offer status should be "pending"
    When the post owner logs in and views their offers
    And the owner clicks "Accept Offer"
    Then the booking status should transition to "confirmed"
    And the post status should change from "open" to "booked"
    And the agreed price should be locked at "$60"

  Scenario: Owner rejects a sitter offer (Sad Path)
    Given a pending offer on an owner's care request
    When the owner clicks "Decline Offer"
    Then the offer status should change to "declined"
    And the care post should remain "open" for other sitters to apply
```

### Test that proves this story is done
- **Cucumber:** `features/booking_flow.feature`, scenarios: "Sitter submits offer and owner accepts booking", "Owner rejects a sitter offer"
- **RSpec:** `spec/models/booking_spec.rb`, `spec/services/booking_acceptance_service_spec.rb`, `spec/requests/bookings_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for `Post`, `Booking`/`Offer` with status state transitions.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create Bookings table migration with foreign keys (`post_id`, `owner_id`, `sitter_id`, `agreed_price`, `status`)
- [ ] #TBD: Build BookingAcceptanceService to atomically lock agreed price and update post status
- [ ] #TBD: Build owner review offers UI with accept/reject buttons
- [ ] #TBD: Add email/in-app notification seam alerting sitter of acceptance

/label ~"User Story" ~"Sprint 3" ~"Booking"
