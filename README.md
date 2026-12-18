# Pets-Ward (Team 3)

[![CI/CD Pipeline](https://research-git.uiowa.edu/engr-classes/selt2026fall/project/team3/badges/main/pipeline.svg)](https://research-git.uiowa.edu/engr-classes/selt2026fall/project/team3/-/pipelines)

Pets-Ward is a full-stack Ruby on Rails application connecting pet owners with trusted sitters and caretakers. Built for the Software Engineering: Languages & Tools course at the University of Iowa, Pets-Ward centers around **span-of-time care requests** (such as multi-day vacations or business trips) featuring granular recurring routines, multi-pet coordination, fine-grained privacy controls, and automated deployment.

- **Live Heroku Deployment:** https://pets-ward-team3-ee3eddeaedf2.herokuapp.com/
- **Frontend Design System & AI UI Workflow:** [`planning/design_system.md`](planning/design_system.md) (Apple HIG foundations, Light/Dark design tokens, 9-layer CSS cascade, and human-in-the-loop AI engineering process).
- **Documentation & Sprint Planning:** Available in the [`planning/`](planning/) directory and [GitLab Project Wiki](https://research-git.uiowa.edu/engr-classes/selt2026fall/project/team3/-/wikis/home).
- **Site walkthrough:** [Walkthrough](https://research-git.uiowa.edu/engr-classes/selt2026fall/project/team3/-/wikis/walkthrough) on the wiki.
- **Final release:** `v5.0` (Sprint 5).

---

## Features

- **Accounts and profiles:** sign up as a pet owner, a caretaker or both, with a profile photo, privacy settings for email, phone and address, public profiles, and a My Profile hub with owner and sitter showcases.
- **Pets:** pets with photos and day-by-day care tasks, shared with another account by email.
- **Care requests:** multi-day posts with dates, place, service type, a quoted price, a photo, overnight stays and a daily schedule, visible to everyone, friends only or no one.
- **Browse:** search open care requests by keyword and pet name, and filter by service, place, dates and max price.
- **Offers and bookings:** sitters send offers with a price, owners accept one, and the booking shows on My Bookings and the sitter's My Schedule calendar.
- **Care log:** the sitter marks care tasks done, and both sides see a timeline.
- **Payment and reviews:** simulated payment from the stay's last day, then a star rating and review of the sitter.
- **Social:** friends and mutual friends, comments, and limits on who can see a post or comment.
- **Pet Tips:** a Gemini chatbot with saved-tip fallback that keeps context across a chat, reads uploaded photos and vet documents, and answers about your own pets, posts and bookings when you ask. Chats can be shared as tip posts with pet photos, AI visuals and breed photos from the Pixabay API, in a community Feed tab.
- **Appearance:** light and dark themes.

---

## Technology Stack

- **Framework:** Ruby on Rails 7.2.3
- **Ruby Version:** 3.4.10
- **Database:** PostgreSQL 16
- **Frontend / Dynamic Views:** Hotwire (Turbo Drive, Turbo Frames, Stimulus) & an Apple HIG–inspired modular CSS design system with Light/Dark mode ([`planning/design_system.md`](planning/design_system.md))
- **Authentication:** Rails ActiveModel `has_secure_password` (BCrypt) with 14-day persistent Remember Me tokens
- **Testing:** RSpec (unit/request), Cucumber / Capybara (BDD acceptance scenarios), RuboCop (linting)
- **CI/CD & Hosting:** GitLab CI/CD auto-deploying `main` to Heroku with release-phase database migrations

---

## Local Development Setup

### 1. Prerequisites
- Ruby 3.4.10
- PostgreSQL 16
- Bundler

### 2. Clone and Install Dependencies
```bash
git clone https://research-git.uiowa.edu/engr-classes/selt2026fall/project/team3.git
cd team3
bundle install
```

### 3. Database Initialization
```bash
bundle exec rails db:create
bundle exec rails db:migrate
bundle exec rails db:seed
```

### 4. Optional API Keys

The app runs without these; Pet Tips falls back to saved tips and Pet Images falls back to saved sample photos. In development, put them in a `.env` file in the repo root (it's gitignored). On Heroku, set them with `heroku config:set`.

| Variable | Used for |
| :--- | :--- |
| `GEMINI_API_KEY` | Live Pet Tips answers (Google Gemini) |
| `GEMINI_MODEL` | Optional Gemini model override |
| `PIXABAY_API_KEY` | Breed photos on Pet Images and in Pet Tips |

### 5. Running the Application
```bash
bundle exec rails server
```
Open [http://localhost:3000](http://localhost:3000) in your browser.

---

## Test Suites & Quality Verification

Always run all three checks to verify functionality and code styling:

```bash
# 1. Run RSpec unit and request specs
bundle exec rspec

# 2. Run Cucumber BDD acceptance scenarios
bundle exec cucumber

# 3. Check code style with RuboCop
bundle exec rubocop

# Auto-correct formatting offenses
bundle exec rubocop -a
```

JavaScript system specs (`spec/system/*_js_spec.rb`) need headless Chrome. They run in the manual `js:system-specs` CI job and are skipped locally when Chrome isn't available.

### Coverage

SimpleCov writes a combined RSpec and Cucumber report to `coverage/`. The Sprint 5 report is kept in [`sprint_coverage/sprint_5/`](sprint_coverage/sprint_5/) (open `index.html`): **93.91% line** and **74.98% branch** coverage. Earlier sprints' reports are in the `v2.0` to `v4.0` tags.

---

## Demo Accounts (Seeded)

The database seed (`db/seeds.rb`) provides pre-configured accounts for testing:

| Role | Email | Password |
| :--- | :--- | :--- |
| **Pet Owner** | `demo_owner@example.com` | `PetsWard2026!` |
| **Pet Caretaker** | `demo_sitter@example.com` | `PetsWard2026!` |
| **Dual Role (Owner + Sitter)** | `demo_both@example.com` | `PetsWard2026!` |

---

## Git & Branching Conventions

- **Branch Naming Standard:** Follow conventional commit type format followed by a concise 2-3 word descriptor:
  - `<type>/<2-3-words>` or `<issue-id>-<type>/<2-3-words>`
  - Examples: `feat/care-request`, `feat/pet-card-container`, `fix/nav-link-redirect`, `14-feat/session-duration`
- **Conventional Commits:** `<type>(<scope>): <message>` (e.g. `feat(pet): add card container UI`).
- **Issue Closure:** In merge requests, list each linked issue on its own line (`Closes #<id>`).
- **Reviews:** every merge request has a reviewer who leaves a direct comment before a human merges it. See [`AGENTS.md`](AGENTS.md) for the full team rules.

---

## Teardown

The course requires the Heroku app and its database to be deleted at the end of the project. `bin/rails teardown` does it only with `CONFIRM=yes`; the steps and proof are on the [Teardown](https://research-git.uiowa.edu/engr-classes/selt2026fall/project/team3/-/wikis/teardown) wiki page.

---

## Team Members (Team 3)

- **Liam Anson** (`@lganson`)
- **Justen Crawford** (`@jscrawford`)
- **Christian Srbinov** (`@csrbinov`)
