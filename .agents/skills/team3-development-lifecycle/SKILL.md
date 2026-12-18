---
name: team3-development-lifecycle
description: >-
  Authoritative development, TDD, and verification runbook for Team 3 (Pets-Ward Rails 7.2 application).
  Use whenever implementing any user story or bug fix, running TDD cycles, adding Cucumber scenarios,
  writing RSpec specs, testing UI navigation, or verifying merge requests.
---

# Team 3 Development & TDD Lifecycle Runbook

This skill outlines the strict conventions, operational guardrails, and execution sequence for implementing features in Pets-Ward based on the Sprint 1 retrospective.

---

## 1. Branching & Dependency Strategy

1. **Verify Branch**:
   * Always check current branch: `git branch --show-current`.
   * Never commit or push directly to `main`.
2. **Branch Stacking Protocol**:
   * If your story depends on an unmerged feature or model (e.g. `Pet`, `CareTask`, or `Booking`), **stack your branch** on the dependent feature branch:
     ```bash
     git checkout -b <id>-<feature-name> origin/<dependent-branch>
     ```
   * **Strict No Stubs Rule**: Never write temporary dummy controllers, mock views, stub routes, or duplicate Cucumber steps while waiting. Settle shared models during sprint planning, or stack branches.

---

## 2. Test-Driven Development (TDD) Workflow

Always follow the Red $\rightarrow$ Green $\rightarrow$ Refactor cycle:

### A. Acceptance Tests First (Cucumber - `features/`)
1. Create or update feature files in `features/` matching the user story acceptance criteria.
2. **Click-Through Navigation Requirement (No Orphan Pages)**:
   * Always simulate user navigation using `click_link` and `click_button`.
   * **Do not** jump straight to internal URLs using `visit <path>` for user workflows.
   * Verify that every new page can be reached from the persistent layout banner (`app/views/layouts/_banner.html.erb`) or parent dashboard.
3. **Step Definition Hygiene**:
   * Check `features/step_definitions/` before defining new steps to prevent ambiguous match errors.
   * Leverage shared helpers in `features/step_definitions/login_steps.rb` (`log_in_as(user)`).

### B. Unit & Request Tests (RSpec - `spec/`)
1. **Model Specs (`spec/models/`)**:
   * Test attribute validations (presence, uniqueness, numeric bounds, enums).
   * Test association macros (`belongs_to`, `has_many`, `dependent: :destroy`).
   * Test custom methods and edge cases.
2. **Request Specs (`spec/requests/`)**:
   * Test happy path and HTTP status codes (200, 303, 422).
   * Test unauthenticated access redirects ("Please log in first").
   * Test IDOR boundaries: verifying that attempting to access another user's private data is blocked with an alert or 404.
3. **Preserve Teammate Test Invariants**:
   * Never modify, weaken, or delete an existing test written by a teammate to make new code pass.
   * If an authorization or routing conflict occurs, add a dedicated endpoint (e.g., `PublicProfilesController`) to preserve existing invariants.

### C. Minimum Implementation (Green)
1. Write minimal migrations, models, controllers, and views to satisfy the failing tests.
2. **Mirror Form Constraints**:
   * Ensure model validations mirror form constraints (e.g., non-negative numeric constraints, whitelist enums).
3. **Multi-Line Text Formatting**:
   * Wrap multi-line user input fields (`care_notes`, `bio`) in `simple_format` in views so line breaks and formatting are preserved.

---

## 3. Full Suite Verification Commands

Before staging or opening an MR, **execute all three checks across the entire codebase**:
```bash
bundle exec rspec
bundle exec cucumber
bundle exec rubocop
```
If RuboCop detects formatting issues, auto-correct with:
```bash
bundle exec rubocop -a
```
*Note: Running only a single spec file or a single feature file is strictly prohibited before finishing a story.*

---

## 4. Git Merge Conflicts & Conventional Commits

1. **Inline Conflict Resolution Only**:
   * Never blindly use "Use theirs" or "Use ours" in GitLab or Git.
   * Inspect changes inline, preserve existing routes, and re-run the full test suite (`rspec` + `cucumber`) before pushing.
2. **Conventional Commits**:
   * Format: `<type>(<scope>): <message>`
   * Types: `feat`, `fix`, `test`, `refactor`, `style`, `docs`, `chore`, `ci`
   * Examples:
     * `feat(pet): validate non-negative age and keep care notes line breaks`
     * `test(session): add cucumber scenarios for remember me`

---

## 5. Merge Request Drafting

Draft MR descriptions using `.gitlab/merge_request_templates/default.md`.
* **Title**: Match the parent user story title.
* **Issue Closure**: List each issue on its own line:
  ```markdown
  Closes #17
  Closes #77
  Closes #78
  Closes #79
  ```
* Do not autonomously create or merge MRs via API/MCP.
* **Weekend Deploy Freeze**: Merges to `main` auto-deploy to Heroku. Maintain code freeze over the weekend between sprint tag and Monday planning.
