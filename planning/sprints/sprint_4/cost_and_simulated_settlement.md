# Feature: Cost Negotiation & Simulated Payment Settlement

---

## User Story 1: 3-Stage Price Lifecycle & Sandboxed Payment Settlement

**As a pet owner and a pet sitter completing a booking,**  
**I want the agreed price to be securely settled via a simulated payment path upon booking completion,**  
**So that the transaction is finalized without handling real monetary transactions.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "9. Cost and Payment: a. A post should be able to carry a quoted price. b. An accepted offer should record the agreed price. c. A completed booking should record that payment was settled. d. Payment must use a simulated or sandboxed path. i. Teams must not take real money." — *Project Deliverables-Final.pdf, Req 9a, 9b, 9c, 9d, 9d.i*  
> "A quoted price an agreed price, and a settled one. Simulated or sandboxed payment only; teams must not take real money..." — *One-PageSummary-Final.pdf*

### Acceptance criteria

```gherkin
Feature: Simulated Payment and Price Settlement

  Scenario: Full price lifecycle from quote to settled payment (Happy Path)
    Given an owner creates a care post with a quoted price of "$180.00"
    When a sitter makes an offer for "$160.00" and the owner accepts
    Then the booking agreed price should be recorded as "$160.00"
    When all required tasks for the care span are completed
    And the owner clicks "Settle Payment"
    Then the simulated payment sandbox service should process a transaction for "$160.00"
    And the booking status should update to "settled"
    And a receipt record should show:
      | Quoted Price   | $180.00               |
      | Agreed Price   | $160.00               |
      | Settled Price  | $160.00               |
      | Payment Status | Settled (Simulated)   |

  Scenario: Payment cannot be settled before care tasks are completed (Sad Path)
    Given an active booking with incomplete mandatory tasks
    When the owner attempts to finalize and settle payment
    Then the system should block settlement with message "Cannot settle payment while care tasks are pending"
    And no payment transaction should be logged
```

### Test that proves this story is done
- **Cucumber:** `features/simulated_payment.feature`, scenarios: "Full price lifecycle from quote to settled payment", "Payment cannot be settled before care tasks are completed"
- **RSpec:** `spec/models/payment_transaction_spec.rb`, `spec/services/simulated_payment_gateway_spec.rb`
- **Seams, doubles, fixtures needed:** `SimulatedPaymentGateway` mock service; transaction fixtures. Ensures 0% dependency on real payment processors.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create `payment_transactions` migration (`booking_id`, `amount`, `status`, `simulated_auth_token`, `settled_at`)
- [ ] #TBD: Build `SimulatedPaymentGateway` service enforcing sandbox guarantees (no real card inputs)
- [ ] #TBD: Build owner checkout / settlement view displaying quoted, agreed, and settled amounts

/label ~"User Story" ~"Sprint 4" ~"Finance"
