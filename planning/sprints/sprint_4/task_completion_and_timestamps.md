# Feature: Task Completion & Timestamp Verification

---

## User Story 1: Caretaker Records Performed Tasks with Timestamp

**As a pet caretaker actively sitting during a multi-day booking,**  
**I want to log each recurring task as completed with an accurate timestamp and optional photo/notes,**  
**So that the pet owner has verifiable proof that their pet is receiving all required care on schedule.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "10. Completion and Trust: a. A caretaker should be able to record that a task was performed. b. An owner should be able to see what was performed and when." — *Project Deliverables-Final.pdf, Req 10a, 10b*  
> "A completion record for each task performed." — *One-PageSummary-Final.pdf*

### Acceptance criteria

```gherkin
Feature: Task Completion Logging and Timestamping

  Scenario: Caretaker logs completion of a morning walk (Happy Path)
    Given an active booking between owner "Alice" and sitter "Sam" for Mowgli
    And a required daily task "Morning Walk (30 mins)"
    When Sam marks "Morning Walk" as completed with note "Mowgli had a great walk in the park!"
    Then a task execution record should be created with the current system timestamp
    And the task should display a green "Completed" badge with timestamp on the booking dashboard
    When Alice views her booking dashboard
    Then Alice should see that Mowgli's Morning Walk was completed by Sam with the exact time recorded

  Scenario: Unauthorized user attempts to mark a task as completed (Sad Path)
    Given an active booking between Alice and Sam
    And an unrelated user "Eve"
    When Eve attempts to log completion on Sam's assigned care task
    Then the action should be rejected with "403 Forbidden"
    And no execution record should be saved
```

### Test that proves this story is done
- **Cucumber:** `features/task_execution.feature`, scenarios: "Caretaker logs completion of a morning walk", "Unauthorized user attempts to mark a task as completed"
- **RSpec:** `spec/models/task_execution_spec.rb`, `spec/requests/task_executions_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for active `Booking`, `CareTask`, and `TaskExecution`; ActiveSupport `travel_to` for testing immutable timestamps.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create `task_executions` migration (`booking_id`, `care_task_id`, `performed_at`, `notes`, `photo`)
- [ ] #TBD: Build TaskExecutionsController with `create` action restricted to assigned sitter
- [ ] #TBD: Build real-time owner timeline dashboard showing completed vs pending tasks for the day

/label ~"User Story" ~"Sprint 4" ~"Operations"
