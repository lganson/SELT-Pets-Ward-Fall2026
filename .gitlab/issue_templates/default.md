**As a [kind of stakeholder],**

**I want [do some task],**

**So that [I can achieve some goal].**

<!-- Describe the capability, not every field ("cost fields", not "hourly rate"). Exact inputs go in the scenarios (AGENTS.md rule 10). -->

## Customer need

<!-- Quote or point to the customer's words in the Pets-Ward description, and the requirement number (e.g. 2a, 8b). -->

## Acceptance criteria

<!-- Write these as Cucumber scenarios. Include at least one happy path and one sad path. -->

```gherkin
Feature: [feature name]

  Scenario: [happy path]
    Given ...
    When ...
    Then ...

  Scenario: [sad path]
    Given ...
    When ...
    Then ...
```

## Test that proves this story is done

<!-- Name the files and examples. The story cannot be closed until these pass. -->

- **Cucumber:** `features/[name].feature`, scenarios: ...
- **RSpec:** `spec/[models|requests]/[name]_spec.rb`, examples: ...
- **Seams, doubles, fixtures needed:** ... (or "none", and why)

## Definition of done

- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

## Tasks

<!-- Link the task issues that implement this story, e.g. #12 -->

/label ~"User Story"
