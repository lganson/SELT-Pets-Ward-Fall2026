# Feature: Continuous Heroku Deployment & CI Pipeline

> **Status:** COMPLETED & DELIVERED IN SPRINT 1 (Issue #25, MR !7)  
> **Live Heroku URL:** https://pets-ward-team3-ee3eddeaedf2.herokuapp.com/ (documented in `heroku_url.txt`)  

---

## User Story: Heroku Deployment Pipeline & Release Verification (Issue #25, MR !7)

**As the developer team,**  
**I want the application to automatically build, test, and deploy to Heroku upon merging to main,**  
**So that the customer and teaching team can review the live, working application starting in Sprint 1.**

**Story Points: 3** · **Owner: Justen** · **Status: Merged in !7**

### Customer need
> "Sprint 2 (Nov 9 to Nov 13) — A post that is a real care request. Deployed to Heroku from this sprint on. HW6 due." — *One-PageSummary-Final.pdf*  
> *(Note: Delivered early in Sprint 1 per TA milestone guidelines)*

### Acceptance criteria (Verified)

```gherkin
Feature: Heroku Continuous Deployment

  Scenario: Application is successfully deployed and reachable on Heroku (Happy Path)
    Given commits are merged to the "main" branch
    When the GitLab CI pipeline completes linting and test stages
    Then the deploy stage should push the build to Heroku
    And release phase should execute database migrations ("rails db:migrate")
    And the application root URL on Heroku should respond with HTTP 200 OK
    And users should be able to create accounts and log in on the live Heroku environment

  Scenario: CI pipeline halts deployment on failing tests (Sad Path)
    Given a commit contains a failing RSpec or Cucumber test, or RuboCop offense
    When the CI pipeline executes the lint and test stages
    Then the CI job should fail
    And deployment to Heroku should be automatically aborted
```

### Implementation Architecture
1. **PaaS Configuration**:
   - `Procfile` defining `web: bundle exec puma -C config/puma.rb` and `release: bundle exec rails db:migrate`.
   - `config/database.yml`: Production uses `DATABASE_URL` with thread-safe pooling.
2. **Fail-Fast Startup Guard (`lib/required_config.rb`)**:
   - Halts boot immediately if `DATABASE_URL` or `SECRET_KEY_BASE` is missing, listing the exact variables.
3. **CI/CD Automation (`.gitlab-ci.yml`)**:
   - Isolated `postgres:16` service for tests.
   - Stages: `lint`, `test`, and `deploy` (deploy only runs on pushes to `main`).
   - Pushes to Heroku via masked `HEROKU_API_KEY` and tests `GET /up` returns 200.

### Tests that prove this story is done
- **RSpec:**
  - `spec/requests/health_spec.rb`: Tests `GET /up` returns HTTP 200 OK.
  - `spec/lib/required_config_spec.rb`: 4 unit tests verifying configuration presence, missing variable identification, and blank value detection.
  - `spec/seeds_spec.rb`: 4 tests verifying demo accounts, pet seeds, passwords, and idempotency.

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass (health check and required config)
- [x] Child tasks closed (#62, #63, #64)
- [x] Merged to main through MR !7
- [x] Live Heroku URL verified and saved in `heroku_url.txt`
