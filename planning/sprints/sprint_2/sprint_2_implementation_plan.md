# Sprint 2 Implementation Plan: Real Care Requests & Recurring Tasks

> **Sprint Duration:** Nov 9 – Nov 13 (Week 2)  
> **Milestone Goal:** Transform private draft posts into multi-day care requests featuring designated places, multi-pet assignments, and granular recurring care tasks (with daily frequencies, durations, and overnight flags).  
> **Deliverables Covered:** Requirement 3b (edit/delete/manage posts), Requirement 8a-e (date ranges, place naming, recurring care tasks, durations, overnight flag).  
> **Infrastructure Status:** Heroku deployment with automated CI/CD and PostgreSQL was **completed early in Sprint 1 (!7)** and is already live: https://pets-ward-team3-ee3eddeaedf2.herokuapp.com/.  
> **Reference Architecture:** `planning/project_planning.md` (Sections 3.3, 4, 8.1).  

---

## 1. User Stories & Acceptance Scope

| Story ID | Story Title | Target Deliverable | Est. Points | Primary Owner | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **S2-US1** | Span-of-Time Care Request with Location & Multi-Pet Assignment | Req 3b, 8a, 8b | 5 pts | Dev 2 | Planned |
| **S2-US2** | Recurring Care Tasks with Frequency, Duration & Overnight Flags | Req 8c, 8d, 8e | 5 pts | Dev 2 | Planned |
| **S2-UI**  | Dynamic Nested Task Form (Stimulus + Turbo Frames) | UI / Hotwire | 3 pts | Dev 1 | Planned |
| **S2-OPS** | Heroku Production Pipeline, PostgreSQL & CI Deployment | Deliverable | 3 pts | Dev 3 | **DONE in Sprint 1 (!7)** |

**Estimated Points Remaining for Sprint 2:** 13 pts

---

## 2. Infrastructure & Heroku Status (Delivered in Sprint 1)

The deployment pipeline is already operational:
- **`Procfile`**: Puma web server + automated release migrations (`rails db:migrate`).
- **`config/database.yml`**: Uses Heroku `DATABASE_URL`.
- **Fail-Fast Configuration (`lib/required_config.rb`)**: Guards production startup against missing environment keys (`DATABASE_URL`, `SECRET_KEY_BASE`).
- **CI/CD (`.gitlab-ci.yml`)**: Runs `rubocop`, `rspec`, and `cucumber` on isolated Postgres 16 container; pushes automatically to Heroku when `main` passes all suites.
- **Health Verification**: Production `/up` returns HTTP 200 OK.

---

## 3. Database Schema & Migrations

### 3.1. Expand Existing `posts` Table
*(Note: `posts` was initially created in Sprint 1 with `pet_owner_profile_id`, `title`, and `visibility`)*:
```ruby
class AddScheduleAndPlaceToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :start_date, :date
    add_column :posts, :end_date, :date
    add_column :posts, :place_type, :string, default: "owners_home" # "owners_home", "caretakers_home", "boarding_site"
    add_column :posts, :place_address, :string
    add_column :posts, :quoted_price, :decimal, precision: 8, scale: 2, default: 0.0
    add_column :posts, :description, :text

    add_index :posts, [:start_date, :end_date]
    add_index :posts, :place_type
  end
end
```

### 3.2. `post_pets` Join Table (Multi-Pet Assignment)
*(Note: `post_pets` was already created in Sprint 1 with `post_id` and `pet_id` with a compound unique index. No new migration needed; associations are active)*.

### 3.3. `care_tasks` Table (Recurring Tasks Engine)
> **Sprint 1 Retrospective Action Item**: Agree upon and merge this shared migration on **Day 1** of Sprint 2 so all team members can build upon it in parallel without stubs.

```ruby
class CreateCareTasks < ActiveRecord::Migration[7.2]
  def change
    create_table :care_tasks do |t|
      t.references :post, null: false, foreign_key: true, index: true
      t.string :service_type, null: false # "walking", "feeding", "playtime", "medication", "overnight_stay", "grooming", "other"
      t.integer :recurrences_per_day, default: 1, null: false
      t.integer :duration_minutes, default: 15, null: false
      t.boolean :is_overnight, default: false, null: false
      t.boolean :is_mandatory, default: true, null: false
      t.text :instructions

      t.timestamps
    end

    add_index :care_tasks, :service_type
    add_index :care_tasks, :is_overnight
  end
end
```

---

## 4. Domain Models & Validations

### 4.1. `Post` Model Updates (`app/models/post.rb`)
- Associations:
  - `has_many :post_pets, dependent: :destroy`
  - `has_many :pets, through: :post_pets`
  - `has_many :care_tasks, dependent: :destroy, inverse_of: :post`
  - `accepts_nested_attributes_for :care_tasks, allow_destroy: true, reject_if: :all_blank`
- Enums:
  - `place_type`: `{ owners_home: "owners_home", caretakers_home: "caretakers_home", boarding_site: "boarding_site" }`
- Validations:
  - `start_date`, `end_date`, `place_type`: presence.
  - `validate :end_date_after_or_equal_to_start_date`
  - `validate :start_date_not_in_past`, on: :create
  - `validate :at_least_one_pet_assigned`
- Helpers:
  - `duration_days`: `(end_date - start_date).to_i + 1`
  - `has_overnight_care?`: `care_tasks.any?(&:is_overnight?)`

### 4.2. `CareTask` Model (`app/models/care_task.rb`)
- Belongs to `post`.
- Enums:
  - `service_type`: `{ walking: "walking", feeding: "feeding", playtime: "playtime", medication: "medication", overnight_stay: "overnight_stay", grooming: "grooming", other_service: "other" }`
- Validations:
  - `service_type`: presence.
  - `recurrences_per_day`: numericality greater than 0.
  - `duration_minutes`: numericality greater than 0.
- Callbacks:
  - Automatically flags `is_overnight = true` if `service_type == "overnight_stay"`.

---

## 5. Hotwire & Stimulus UI Components

### 5.1. Dynamic Care Task Form (`app/javascript/controllers/nested_form_controller.js`)
- Stimulus controller that enables pet owners to dynamically click "+ Add Care Task" or "Remove Task" on the post creation/edit page.
- Injects a new `<fieldset class="card p-3 mb-3 care-task-fields">` template using timestamped indexes matching Rails `nested_attributes`.

### 5.2. Post Form View (`app/views/posts/_form.html.erb`)
- **Step 1: Date Range & Location:**
  - Date pickers for `start_date` and `end_date` with JavaScript validation preventing reverse ranges.
  - Radio buttons for `place_type` (Owner's Home, Sitter's Home, Boarding Facility).
  - Conditional address text box (pre-filled from owner profile if Owner's Home).
- **Step 2: Assign Pets:**
  - Checkbox collection of `current_account.pet_owner_profile.pets` with avatar and name badges.
- **Step 3: Care Tasks (Nested):**
  - Select service type (e.g. Walking, Feeding, Playtime, Overnight).
  - Number inputs for "Times per day" and "Estimated minutes per occurrence".
  - Checkbox for "Mandatory" vs "Nice-to-Have".
  - Distinct overnight care callout badge when overnight stay is selected.

### 5.3. Summary Card Component (`app/views/posts/_post_card.html.erb`)
- Clean card displaying:
  - Badge for duration (e.g. `3 Days: Nov 20 – Nov 23`).
  - Assigned pet names with species icons.
  - Place badge (`Owner's Home`).
  - Breakdown of daily tasks (e.g., `2x/day Feeding (15m)`, `1x/day Walk (30m)`, `1x/day Overnight Bedtime Routine`).

---

## 6. Verification & Acceptance Testing Strategy

### 6.1. Cucumber Scenarios
1. `features/care_request_post.feature`:
   - Happy Path: Create 3-day vacation request with start/end dates, assigned pet "Mowgli", and designated location "Owner's Home" $\rightarrow$ post created and summary displayed.
   - Sad Path: Attempt creation with end date earlier than start date $\rightarrow$ validation error "End date must be after or equal to start date".
   - Multi-Pet Path: Assign two pets ("Mowgli" and "Luna") to the same vacation request $\rightarrow$ both pets displayed on post card.
   - **Click-Through Navigation**: Scenarios must click links from "My Posts" (`click_link "New Care Request"`) rather than `visit /posts/new`.
2. `features/recurring_care_tasks.feature`:
   - Happy Path: Add 2x/day Feeding (15 min), 1x/day Walking (30 min), 1x/day Playtime (20 min), and 1x Overnight Stay $\rightarrow$ all tasks saved with correct daily frequencies and overnight indicator.
   - Sad Path: Add task with 0 recurrences $\rightarrow$ error "Recurrences per day must be greater than 0".

### 6.2. RSpec Specs
- `spec/models/post_spec.rb`: Date range validations, duration calculation, association cascades.
- `spec/models/care_task_spec.rb`: Frequency/duration validations, overnight flag rules.
- `spec/requests/posts_spec.rb`: Nested attributes parameter parsing and validation error responses.

---

## 7. Team Work Allocation (Sprint 2)

```mermaid
flowchart TD
    subgraph Dev1["Dev 1 (Identity & Nested UI)"]
        D1_1["Nested Form Stimulus Controller"]
        D1_2["Multi-Pet Checkbox UI & Routine Preloader"]
        D1_3["Form Validation Flash & Error Display"]
        D1_4["Cucumber Steps for Multi-Pet Assignment"]
    end

    subgraph Dev2["Dev 2 (Care Posts & Tasks Engine)"]
        D2_1["Post Migrations: Dates, Place & Quoted Price"]
        D2_2["CareTask Model & Nested Attributes"]
        D2_3["Duration & Overnight Business Logic"]
        D2_4["RSpec Post & CareTask Unit Tests"]
    end

    subgraph Dev3["Dev 3 (API Seams & Booking Prep)"]
        D3_1["Post Editing & Delete Endpoints"]
        D3_2["Demo Seed Data for 3-Day Anchor Scenario"]
        D3_3["Public/Private Visibility Controls for Posts"]
        D3_4["CI/CD Monitoring & Performance Smoke Tests"]
    end
```

---

## 8. Sprint 2 Definition of Done Checklist

- [ ] All Cucumber feature files pass cleanly (`care_request_post.feature`, `recurring_care_tasks.feature`).
- [ ] RSpec test suite passes with 0 failures (`bundle exec rspec`).
- [ ] RuboCop static analysis passes with 0 offenses (`bundle exec rubocop`).
- [ ] Multi-day care request with anchor scenario (3-day vacation, 2x feeding, 1x walk, 1x play, overnight stay) created via UI and seed file.
- [ ] Application automatically deploys to Heroku on merge to `main`.
- [ ] Live Heroku URL verified accessible and functional by team.
- [ ] Release tag `v2.0` created and Sprint 2 retrospective documented in GitLab Wiki.
