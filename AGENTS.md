# AGENTS.md

Instructions, conventions, and guardrails for AI coding agents working in this repository.

---

## Strict Git & MCP Safety Guardrails

Under no circumstances should the agent violate these rules:
1. **Never commit directly to `main`**: Always ensure changes are made on a feature branch following the branch naming standard below. Never commit or push directly to `main` without explicit human instruction.
2. **Never create a Merge Request autonomously**: Draft the MR description locally using the template (`.gitlab/merge_request_templates/default.md`), but do not push or create the MR on GitLab via the API/MCP unless explicitly asked by the user.
3. **Never accept or merge a Merge Request**: Merging to `main` or default branches must be done by human team members.

---

## Operational Guardrails (Sprint Retrospective & TA Feedback)

1. **Branch Naming Standard (Conventional Commit Format)**:
   * Branch names **must** follow conventional commit type format followed by a concise 2-3 word descriptor:
     * Format: `<type>/<2-3-words>` or `<issue-id>-<type>/<2-3-words>`
     * Examples: `feat/care-request`, `feat/pet-card-container`, `fix/nav-link-redirect`, `14-feat/session-duration`
   * All feature branches must be merged and closed before the sprint end.
2. **Stack Branches, Never Write Stubs**:
   * If a story depends on another unmerged story (e.g. a shared model like `Pet` or `CareTask`), branch off the dependent feature branch (stacked branch).
   * **Never** invent temporary stub controllers, views, routes, or step definitions while waiting; stubs cause silent merge collisions and duplicated step definition failures.
3. **Preserve Teammate Test Invariants**:
   * **Never** modify, weaken, or delete an existing test written by a teammate to make new code pass.
   * If an existing test fails because of a feature interaction (e.g. account privacy vs profile visibility), resolve it architecturally (e.g. separate `PublicProfilesController`) so authorization invariants remain intact.
4. **Click Through in Cucumber Scenarios (No Orphan Pages)**:
   * Capybara acceptance steps **must click links and buttons** (`click_link`, `click_button`) like a real user instead of using `visit <path>`.
   * Ensure every new view can be navigated to via the persistent header banner or dashboard links.
5. **UI Containers & Card Packaging**:
   * Pet objects, post items, and care tasks must be presented as distinct cards rather than plain unboxed vertical lists. Make these cards photo-first (image on top, text below) with light styling, not heavy borders.
   * Use cards **only** for those objects. Page sections, sidebars, forms, stats, comments, and other lists are separated with whitespace, headings, and hairline dividers, not boxes.
   * **Never nest a card inside a card** (e.g. no care-task cards inside a post card, no gray message box inside an offer card).
   * Page actions such as "Back to My Posts" and "Edit post" are styled as buttons (`btn` classes) like "Delete post", not as plain links.
   * Follow the Apple HIG design tokens, Light/Dark semantic variables, 9-layer CSS cascade, and progressive-enhancement Stimulus patterns documented in [`planning/design_system.md`](planning/design_system.md) (source of truth: `app/assets/stylesheets/01_tokens.css`).
6. **Always Run the Full Test Suite**:
   * Running a single spec file is strictly prohibited before staging or opening an MR.
   * Always run `bundle exec rspec`, `bundle exec cucumber`, and `bundle exec rubocop` across the entire codebase.
7. **Sprint Coverage Reports**:
   * At the end of each sprint, archive the test coverage report in `sprint_coverage/sprint_<N>/` documenting line and branch coverage metrics.
   * Keep only the latest sprint's folder in the repo (Sprint 5 TA requirement). Earlier reports stay in the sprint tags (`v2.0` to `v4.0`).
8. **Inline Conflict Resolution Only**:
   * Never blindly use "Use theirs" or "Use ours" when resolving git merge conflicts. Inspect changes inline, preserve existing routes and actions, and rerun the full test suite before committing.
9. **Mirror UI Constraints in Models & Format Text**:
   * Form validations (e.g. `min: 0` on numbers, enum selects) must have matching model validations and database constraints.
   * Multi-line user text (e.g. `care_notes`, `bio`) must be formatted with `simple_format` in views to preserve line breaks.
10. **User Story Writing & Stakeholder Perspective**:
    * Abstract the "I want" clause slightly: focus on user capability, identity, and personalization rather than locking down every single input field in the story description. Reserve exact input specifications for Gherkin acceptance criteria.
    * Describe groups of capability (e.g. "cost fields", "timing fields") instead of exact items (e.g. "hourly rate", "start and end date"). Listing exact items commits us to building every one of them.
    * Account for all key stakeholders: Pet Owners, Service Providers / Businesses (Boarding Facilities), and Developers/System Admins.
    * Keep reasoning professional and stakeholder-inclusive.
11. **One `Closes #` Per Line in MR Descriptions**:
    * In MR descriptions, list each issue on its own line:
      ```markdown
      Closes #12
      Closes #69
      Closes #70
      ```
    * Combining multiple issue IDs on one line prevents GitLab from auto-closing tasks.
12. **Weekend Production Deploy Freeze**:
    * Merges to `main` auto-deploy to Heroku via GitLab CI. Observe weekend code freezes between the sprint tag and Monday planning.
13. **Conventional Commits for Applied Suggestions**:
    * When applying a GitLab review suggestion, replace the default "Apply N suggestion(s) to N file(s)" message with a conventional commit message (e.g. `fix(post): add maxlength to the instructions field`).
14. **Every MR Gets a Direct Review Comment**:
    * Every MR has a reviewer set. Before merging, the reviewer leaves at least one direct comment (a suggestion, a question, or what they checked), not only an approval.
15. **Small MRs**:
    * An MR resolves one or two user stories and their tasks. Split larger work into stacked MRs.
16. **Task Labels and Estimates**:
    * Every task issue gets a priority label (`High`, `Medium`, `Low`) and an hour estimate (`/estimate 2h`), plus the same milestone and assignee as its parent story.
17. **Milestone Descriptions**:
    * Each sprint milestone's description lists the sprint goal, the dates, and the stories with their points.

---

## Domain Naming Conventions

Always align naming with the production database schema and models:
- **`Account` (`accounts`)**: Unified identity record (`User = Account` alias for backward compatibility).
- **`PetOwnerProfile` (`pet_owner_profiles`)**: Profile for pet owners (`has_many :pets, dependent: :destroy`, `has_many :posts, dependent: :destroy`).
- **`CaretakerProfile` (`caretaker_profiles`)**: Profile for pet sitters/caretakers (`bio`, `services_offered`, `area`). Must support view, edit, and deactivation.
- **`Pet` (`pets`)**: Belongs to `PetOwnerProfile`, NOT directly to `Account`.
- **`Post` (`posts`)**: Care request posts belonging to `PetOwnerProfile`, NOT directly to `Account`.
- **`PostPet` (`post_pets`)**: Join table associating a post with one or more owned pets.
- **`phone_number`**: The contact phone column name (not `phone`).
- **Privacy Attributes**: `privacy_level` (`standard`, `strict`, `public`), `phone_privacy`, `address_privacy`, `email_privacy` (`public`, `friends_only`, `private`).
- **Public Profiles**: Managed via `PublicProfilesController` at `/public_profiles/:id`. The `/account` dashboard remains strictly private to the authenticated owner.

---

## Important Directory Map

| Path | Description |
| :--- | :--- |
| `planning/process.md` | Authoritative step-by-step TDD feature implementation guide. |
| `planning/design_system.md` | Apple HIG–inspired frontend design system, token reference, CSS cascade, and AI-assisted UI workflow. |
| `planning/project_planning.md` | High-level roadmap, architecture, and team agreements. |
| `planning/sprints/` | Detailed sprint breakdowns and markdown user stories. |
| `sprint_coverage/` | Preserved test coverage reports for each sprint boundary. |
| `app/assets/stylesheets/01_tokens.css` | Semantic design tokens for typography, spacing, Light/Dark palettes, surfaces, and motion. |
| `app/models/` | ActiveRecord models and business logic. |
| `app/controllers/` | Rails controllers. |
| `app/views/` | ERB templates and views. |
| `spec/` | RSpec test suite (`requests/`, `models/`, `factories/`, `lib/`). |
| `features/` | Cucumber integration & acceptance scenarios. |
| `.gitlab/issue_templates/` | Issue templates for user stories and tasks. |
| `.gitlab/merge_request_templates/` | Standard MR description template. |

---

## Development & Quality Workflow

Always follow the 10-step process defined in [`planning/process.md`](planning/process.md):
1. **TDD First**: Write failing Cucumber/RSpec tests before writing application code.
2. **Commands**:
   * Run RSpec: `bundle exec rspec`
   * Run Cucumber: `bundle exec cucumber`
   * Check style: `bundle exec rubocop`
   * Auto-correct style: `bundle exec rubocop -a`
3. **Conventional Commits & Branches**:
   * Branch: `<type>/<2-3-words>` (e.g. `feat/care-request`)
   * Commit: `<type>(<scope>): <message>` (e.g. `feat(account): add user deletion with dependent destroy`).
