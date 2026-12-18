# Feature: Recurring Care Tasks, Durations & Overnight Stays

---

## User Story 1: Recurring Daily Care Tasks with Durations

**As a pet owner creating a care request,**  
**I want to specify recurring daily tasks (like feeding and walking) with expected frequency and duration,**  
**So that caretakers know the precise routine expected each day of the vacation span.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "The anchor scenario is a three-day vacation: feed the pet twice a day, walk it once a day, play with it for twenty minutes once a day..." — *One-PageSummary-Final.pdf*  
> "8. Schedule and Place: c. A care task should recur a given number of times per day. d. A care task should be able to carry a duration." — *Project Deliverables-Final.pdf, Req 8c, 8d*

### Acceptance criteria

```gherkin
Feature: Recurring Care Tasks Specification

  Scenario: Adding recurring tasks with daily frequencies and durations (Happy Path)
    Given I am creating a care request for a 3-day vacation
    When I add the following care tasks:
      | Service Type | Recurrences Per Day | Duration (Minutes) | Priority  |
      | Feeding      | 2                   | 15                 | Mandatory |
      | Walking      | 1                   | 30                 | Mandatory |
      | Playtime     | 1                   | 20                 | Mandatory |
    And I submit the care request
    Then the post should display all 3 recurring care tasks
    And the post summary should show "Daily: 2x Feeding (15m), 1x Walking (30m), 1x Playtime (20m)"

  Scenario: Adding a task with zero or negative recurrence (Sad Path)
    Given I am creating a care request
    When I add a task with recurrences per day set to "0"
    Then I should see a validation error "Recurrences per day must be greater than 0"
    And the task should not be added
```

### Test that proves this story is done
- **Cucumber:** `features/recurring_care_tasks.feature`, scenarios: "Adding recurring tasks with daily frequencies and durations", "Adding a task with zero or negative recurrence"
- **RSpec:** `spec/models/care_task_spec.rb`, `spec/requests/care_tasks_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for `CareTask` associated with `Post`; nested attributes handling in Rails controller.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create `care_tasks` table with foreign key `post_id`, `service_type`, `recurrences_per_day`, `duration_minutes`, `is_mandatory`
- [ ] #TBD: Configure nested form handling in Post model via `accepts_nested_attributes_for :care_tasks`
- [ ] #TBD: Build dynamic Stimulus controller for adding/removing task rows dynamically in the post form
- [ ] #TBD: Write RSpec unit tests for task validation rules

/label ~"User Story" ~"Sprint 2" ~"Care Tasks"

---

## User Story 2: Distinct Overnight Care Stays

**As a pet owner needing overnight supervision,**  
**I want to explicitly flag overnight stay care distinctly from standard daytime check-ins,**  
**So that sitters who only do daytime visits are not assigned overnight responsibilities.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "Overnight stays as a distinct kind of care..." — *One-PageSummary-Final.pdf*  
> "8. Schedule and Place: e. Overnight stays should be distinguishable from daytime care." — *Project Deliverables-Final.pdf, Req 8e*

### Acceptance criteria

```gherkin
Feature: Overnight Stay Care Distinction

  Scenario: Designating overnight care on a multi-day post (Happy Path)
    Given I am creating a 3-day care request post
    When I check "Overnight Stay Required" with nighttime instructions "Corral Mowgli into guest bedroom with favorite toy"
    Then the post should be tagged with an "Overnight Stay" badge
    And it should be clearly distinguished from daytime-only drop-in care requests

  Scenario: Post with daytime tasks only does not carry overnight requirements
    Given I create a care request with only walking and feeding tasks
    When I leave "Overnight Stay Required" unchecked
    Then the post should be labeled as "Daytime Care Only"
```

### Test that proves this story is done
- **Cucumber:** `features/overnight_care.feature`, scenarios: "Designating overnight care on a multi-day post", "Post with daytime tasks only does not carry overnight requirements"
- **RSpec:** `spec/models/post_spec.rb`, `spec/models/care_task_spec.rb`
- **Seams, doubles, fixtures needed:** Boolean flags `is_overnight` on `care_tasks` or `has_overnight` on `posts`.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Add `is_overnight` boolean flag to care_tasks and helper scope on posts
- [ ] #TBD: Add UI toggle and overnight badges in the care request view
- [ ] #TBD: Implement filtering helper distinguishing daytime vs overnight jobs

/label ~"User Story" ~"Sprint 2" ~"Care Tasks"
