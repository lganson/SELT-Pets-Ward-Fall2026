# Sprint 1 Implementation Plan: Accounts, Authentication & Private Posts

> **Sprint Duration:** Nov 2 – Nov 6 (Week 1) — **COMPLETED**  
> **Milestone Goal:** Deliver a working Rails 7.2 application with secure dual-role accounts, session retention, pet management with routine instructions, and private draft care post creation, fully verified by Cucumber and RSpec suites.  
> **Deliverables Covered:** Requirement 1a-d, Requirement 2a-b, Requirement 3a, 3c, Heroku PaaS Deployment with auto-deploying GitLab CI/CD.  
> **Velocity Delivered:** 25 Story Points (22 planned + 3 for #25 Deploy to Heroku).  
> **Live Heroku URL:** https://pets-ward-team3-ee3eddeaedf2.herokuapp.com/ (Release tag `v1.0`)  
> **Retrospective:** Documented in GitLab Wiki (`sprint-1`).

---

## 1. Delivered User Stories & Merge Requests

All 10 planned stories were fully delivered and merged to `main`:

| Story ID | Story Title | Deliverable | Points | Owner | MR | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **#5** | Sign up for an account | Req 1a, 1d | 2 pts | Liam | !2 | Merged |
| **#12** | Log in and log out | Req 1b | 2 pts | Liam | !3 | Merged |
| **#14** | Session duration ("Remember me") | Req 1c | 2 pts | Justen | !8 | Merged |
| **#15** | Manage only my own account | Req 1a, 1d | 3 pts | Liam | !10 | Merged |
| **#13** | Set up owner or sitter profile | Req 1a | 3 pts | Chris | !9 | Merged |
| **#16** | Control who sees my personal details | Req 1d | 3 pts | Chris | !12 | Merged |
| **#6** | Add a pet to my owner profile | Req 2a | 2 pts | Justen | !5 | Merged |
| **#20** | Edit or remove a pet | Req 2b | 2 pts | Justen | !6 | Merged |
| **#17** | Draft private post | Req 3a, 3c | 3 pts | Chris | !11 | Merged |
| **#25** | Deploy to Heroku | Deliverable | 3 pts | Justen | !7 | Merged |
| **—** | Navigation links hotfix | Req 6b | — | Justen | !13 | Merged |

**Points Planned:** 25 · **Points Completed (Velocity):** 25 · **Completion Rate:** 100%

---

## 2. Gemfile & Production Environment Setup

Delivered gem configuration in `Gemfile`:
- `bcrypt (~> 3.1.7)`: Secure password hashing and remember token hashing.
- `pg`: PostgreSQL database adapter for development, test, and Heroku production.
- `puma`: Production web server specified in `Procfile`.
- `rspec-rails (~> 7.1)` & `factory_bot_rails (~> 6.4)`: Unit and request test suites.
- `cucumber-rails (~> 3.1)` & `database_cleaner-active_record`: Integration test runner with remote URL support.
- `rubocop-rails-omakase`: Styling and static analysis.

### Infrastructure & Release Automation
- `Procfile`:
  ```yaml
  web: bundle exec puma -C config/puma.rb
  release: bundle exec rails db:migrate
  ```
- `lib/required_config.rb`: Fail-fast check ensuring production boots only with valid `DATABASE_URL` and `SECRET_KEY_BASE`.
- `.gitlab-ci.yml`: Automated CI pipeline with `lint` (RuboCop), `test` (RSpec, Cucumber against a `postgres:16` service container), and `deploy` (Heroku auto-deploy on merge to `main` with health check verification).

---

## 3. Database Schema & Models Delivered

From `db/schema.rb` at Sprint 1 close:

```mermaid
erDiagram
    ACCOUNTS ||--o| PET_OWNER_PROFILES : "has one"
    ACCOUNTS ||--o| CARETAKER_PROFILES : "has one"
    PET_OWNER_PROFILES ||--o{ PETS : "has many"
    PET_OWNER_PROFILES ||--o{ POSTS : "has many"
    POSTS ||--|{ POST_PETS : "tags"
    PETS ||--o{ POST_PETS : "tagged in"

    ACCOUNTS {
        bigint id PK
        string email "unique, required"
        string password_digest "BCrypt, required"
        string first_name "required"
        string last_name "required"
        string phone_number
        string address
        string phone_privacy "public, friends_only, private"
        string address_privacy "public, friends_only, private"
        string email_privacy "public, friends_only, private"
        string privacy_level "standard, strict, public"
        string remember_token_digest "BCrypt"
    }
    PET_OWNER_PROFILES {
        bigint id PK
        bigint account_id FK "unique"
    }
    CARETAKER_PROFILES {
        bigint id PK
        bigint account_id FK "unique"
        text bio
        string services_offered
        string area
    }
    PETS {
        bigint id PK
        bigint pet_owner_profile_id FK "required"
        string name "required"
        string species "required"
        string breed
        integer age "min: 0"
        text care_notes
    }
    POSTS {
        bigint id PK
        bigint pet_owner_profile_id FK "required"
        string title "required"
        string visibility "default private"
    }
    POST_PETS {
        bigint id PK
        bigint post_id FK "required"
        bigint pet_id FK "required"
    }
```

---

## 4. Security & Architecture Boundaries

1. **Authentication & Session Fixation Protection**:
   * Uses `reset_session` on login before populating `session[:account_id]`.
   * Standardized all session operations strictly on `session[:account_id]`.
2. **Remember Me Expiration (14 Days)**:
   * Random token generated via `SecureRandom.urlsafe_base64`; only its BCrypt digest is stored in `remember_token_digest`.
   * Stored in signed, HTTP-only cookie with a 14-day expiry.
3. **Strict IDOR Prevention on Accounts**:
   * Visitors can only view and edit their own account at `/account`. Other account IDs redirect with an alert.
   * Modifying account details or passwords strictly requires verifying `current_password`.
4. **Public Profile Separation**:
   * External users view profiles through `PublicProfilesController` at `/public_profiles/:id`, which displays only name, role badges, and fields set to `public`.
5. **Pet & Post Scoping**:
   * Pets and posts belong to `PetOwnerProfile` and are strictly scoped through `current_account.pet_owner_profile`.
   * Non-owners receive authorization redirects ("You can only manage your own pets") or 404s ("Post not found").

---

## 5. UI, Views & Navigation

- Shared banner partial (`app/views/layouts/_banner.html.erb`):
  - Logged out: "Sign Up", "Log in".
  - Logged in: "Logged in as <first_name>", "My Profile", "My Account", "Log out".
  - Owner role: "My Pets", "My Posts".
- Formatting: All multi-line user textareas (`care_notes`, `bio`) use `simple_format` to preserve line breaks.
- All Sprint 1 pages are reachable by clicking links in the interface (verified via Capybara navigation tests in !13).

---

## 6. Verification & Automated Test Suite

- **Cucumber Suites (`features/`)**:
  - `features/sign_up.feature`: 5 scenarios (registration, dual-role, validation).
  - `features/login.feature`: 2 scenarios (login, logout, bad credentials).
  - `features/remember_me.feature`: 3 scenarios (14-day retention, expiry, no cookie).
  - `features/edit_profile.feature`: 6 scenarios (name, phone, password update with current password).
  - `features/profiles.feature`: 3 scenarios (owner/sitter profile creation).
  - `features/privacy.feature`: 3 scenarios (per-field privacy selects).
  - `features/add_pet.feature`: 2 scenarios (add pet, validations).
  - `features/manage_pet.feature`: 3 scenarios (view, edit, remove pet).
  - `features/private_post.feature`: 3 scenarios (private post creation, pet tagging).
  - `features/navigation.feature`: 5 scenarios (click-through verification).
- **RSpec Suites (`spec/`)**:
  - Model specs: `spec/models/account_spec.rb`, `spec/models/pet_spec.rb`, `spec/models/post_spec.rb`, `spec/models/pet_owner_profile_spec.rb`, `spec/models/caretaker_profile_spec.rb`.
  - Request specs: `spec/requests/accounts_spec.rb`, `spec/requests/sessions_spec.rb`, `spec/requests/pets_spec.rb`, `spec/requests/profiles_spec.rb`, `spec/requests/public_profiles_spec.rb`, `spec/requests/health_spec.rb`.
  - Lib specs: `spec/lib/required_config_spec.rb`.
  - Seeds spec: `spec/seeds_spec.rb`.
- **Deterministic Seeds (`db/seeds.rb`)**:
  - Generates demo accounts: `demo_owner@example.com`, `demo_sitter@example.com`, `demo_both@example.com` (password `PetsWard2026!`). Safe to rerun with zero duplicate records.

---

## 7. Sprint 1 Definition of Done Checklist

- [x] All Cucumber acceptance feature files pass cleanly (35 scenarios, 162 steps).
- [x] RSpec test suite passes with 0 failures (126 examples, 0 failures).
- [x] RuboCop static analysis passes with 0 offenses.
- [x] Database seeds (`db/seeds.rb`) run idempotently and seed demo users and pets.
- [x] All 10 user stories reviewed, tested, and merged to `main`.
- [x] Continuous deployment pipeline on GitLab passes and automatically deploys `main` to Heroku.
- [x] Live Heroku deployment verified at https://pets-ward-team3-ee3eddeaedf2.herokuapp.com/.
- [x] Sprint 1 Retrospective documented in GitLab Wiki.
