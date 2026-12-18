# Development & Feature Implementation Process

This document defines the standard lifecycle for implementing any user story or feature in the project. Both human developers and AI pair programmers must follow these steps.

---

## Git & MCP Safety Guardrails (Strict Rules)

To ensure repository stability and strict human oversight:
1. **NO direct commits to `main`**: Never commit directly to the `main` or production branch. All work must occur on a dedicated feature branch named `<type>/<2-3-words>` (e.g. `feat/care-request`), as in `AGENTS.md`.
2. **NO autonomous merge request creation**: Never create or push a Merge Request via GitLab MCP/API without explicit human review and command. Draft the MR description locally using `.gitlab/merge_request_templates/default.md` first.
3. **NO autonomous merge/acceptance**: Never accept or merge any Merge Request on your own. Merging must be performed by human team members.

---

## 10-Step Feature Lifecycle

### Phase 1: Preparation & Scope
1. **Branch Setup & Dependency Strategy**:
   * Confirm you are on a feature branch branched off latest `main`.
   * **Branch Stacking Protocol**: If your story depends on an unmerged feature or model (e.g., shared models like `CareTask` or `Booking`), branch directly off that unmerged feature branch rather than `main`.
   * **No Stubs Rule**: Never build temporary mock controllers, models, routes, or step definitions to work around an unmerged dependency. Settle shared models first or stack branches.
2. **Analyze Requirements & Patterns**:
   * Inspect the GitLab issue / user story in `planning/sprints/`.
   * Review wireframes and design mockups in [`planning/wireframes/dashboard_designs.md`](planning/wireframes/dashboard_designs.md) for UI layout patterns, card container packaging, and navigation conventions.
   * Align naming with established domain models: `Account`, `PetOwnerProfile`, `CaretakerProfile`, `Pet`, `Post`, `PostPet`, and `phone_number`.
   * Verify what existing models, associations, and helpers already exist to avoid duplicate migrations or contradictory schema.

### Phase 2: Test-Driven Development (TDD)
3. **Write Failing Tests First (Red)**:
   * **Cucumber Acceptance Scenarios (`features/`)**:
     * Add/update scenarios based on the user story acceptance criteria.
     * **Click-Through Navigation Requirement**: Capybara steps must interact with links and buttons (`click_link`, `click_button`) just as a real user would. Do not use `visit <path>` to bypass navigation, as this hides missing navigation links and orphan pages.
   * **RSpec Unit & Request Specs (`spec/`)**:
     * Add model specs (`spec/models/`) covering attribute validations, association options (`belongs_to`, `has_many`, `dependent: :destroy`), and custom model logic.
     * Add request specs (`spec/requests/`) testing authorization boundaries (IDOR), session states, parameters permitting, valid/invalid requests, and HTTP redirect statuses.
   * **Preserve Teammate Test Invariants**: Never weaken or alter an existing test to make new code pass. If an authorization or routing interaction occurs, add dedicated endpoints (such as `PublicProfilesController`) to preserve existing invariants.
   * Run the test suite to confirm tests fail for the intended reasons.
4. **Implement Minimum Feature Code (Green)**:
   * Write only the necessary code (migrations, routes, models, controllers, views) to make the failing tests pass.
   * **UI Containers & Card Packaging**: Pet objects, posts, and care tasks must be wrapped in structured visual cards rather than raw vertical lists, matching guidelines in [`planning/wireframes/dashboard_designs.md`](planning/wireframes/dashboard_designs.md) and AGENTS.md Rule 5.
   * **Mirror Form Constraints**: All form validations (e.g., non-negative integer age, enum select options) must be backed by model validations and database constraints.
   * **Multi-Line Text Formatting**: In views, wrap multi-line text input (such as `care_notes` or sitter `bio`) in `simple_format` to preserve line breaks and spacing.
5. **Run & Iterate**:
   * Run `bundle exec rspec` and `bundle exec cucumber`.
   * Fix failures and repeat until tests pass cleanly.

### Phase 3: Hardening & Edge Cases
6. **Security & Boundary Check**:
   * Test edge cases: unauthenticated access redirects ("Please log in first"), IDOR prevention (redirecting users trying to access another user's private data), invalid params rejection, and cascading deletes (`dependent: :destroy`).
   * Add test coverage for any gaps discovered.
7. **Documentation**:
   * Add clear docstrings and comments for non-obvious logic, security filters, or domain associations.

### Phase 4: Quality & Verification
8. **Code Styling & Full Suite Verification**:
   * Run `bundle exec rubocop` and resolve offenses (`bundle exec rubocop -a`).
   * **Execute the FULL test suite**: You must run all three commands across the entire repository before committing or staging:
     ```bash
     bundle exec rspec
     bundle exec cucumber
     bundle exec rubocop
     ```
     Running only a single spec file is strictly prohibited.
9. **Inline Conflict Resolution & Verification**:
   * Keep feature branches up-to-date with `main`.
   * If merge conflicts arise, resolve them inline with careful inspection—**never** use "Use theirs" or "Use ours".
   * Re-run `bundle exec rspec` and `bundle exec cucumber` after resolving conflicts.

### Phase 5: Commits & MR Drafting
10. **Draft MR (Do NOT Submit)**:
    * Title the MR after the user story (e.g. `Draft private post` or `Edit or remove a pet`).
    * Draft the MR description locally using `.gitlab/merge_request_templates/default.md`.
    * **Multi-Line Issue Closure**: Write each `Closes #<id>` on its own line for the parent user story and all child tasks:
      ```markdown
      Closes #17
      Closes #77
      Closes #78
      Closes #79
      ```
    * Do not push or create the MR on GitLab autonomously without explicit human command.
    * Note: Merges to `main` auto-deploy to Heroku. Observe weekend code freezes between the sprint tag and Monday planning.

---

## Commit Guidelines (Conventional Commits)

Commit small and commit often as logical milestones are reached.
* **Format**: `<type>(<scope>): <short description>` (all lowercase type, scope in parentheses).
  * Examples: `feat(pet): validate non-negative age and keep care notes line breaks`, `test(session): add cucumber scenarios for remember me`.
* **Types**: `feat`, `fix`, `test`, `refactor`, `style`, `docs`, `chore`, `ci`.
* **Grouping**: Group changes logically so git history is clean, atomic, and easy to revert or bisect.
