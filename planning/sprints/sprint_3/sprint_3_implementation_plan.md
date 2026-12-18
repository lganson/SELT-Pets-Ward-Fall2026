# Sprint 3 Implementation Plan: Public Feeds, Service Search & End-to-End Booking Flow

> **Sprint Duration:** Nov 16 – Nov 20 (Week 3)  
> **Milestone Goal:** Deliver public visibility for care requests and sitter profiles, multi-criteria service filtering with Turbo Frames, and a complete end-to-end single service booking workflow (sitter offer $\rightarrow$ owner acceptance $\rightarrow$ locked agreed price) ready for Oral Exam demonstrations.  
> **Deliverables Covered:** Requirement 4a, 4b, 4c, Requirement 9b, Oral Exam Demo Readiness.  
> **Reference Architecture:** `Planning/project_planning.md` (Sections 3.1, 3.4, 5, 6) & `Planning/system_design_and_gem_decisions.md`.

---

## 1. User Stories & Acceptance Scope

| Story ID | Story Title | Target Deliverable | Est. Points | Primary Owner |
| :--- | :--- | :--- | :--- | :--- |
| **S3-US1** | Public Feeds & Caretaker Public Profiles | Req 4a, 4b | 3 pts | Dev 1 |
| **S3-US2** | Service Search & Multi-Criteria Filtering (Turbo Frames) | Req 4c, 6a | 5 pts | Dev 2 |
| **S3-US3** | End-to-End Booking Workflow (Sitter Offer $\rightarrow$ Owner Accept) | Req 9b (Oral Exam) | 5 pts | Dev 3 |
| **S3-DEMO**| Oral Exam Demo Script & Deterministic Seed Data | Milestone | 2 pts | All Devs |

---

## 2. Database Schema & Migrations

### 2.1. Add `post_type` to `posts` Table
```ruby
class AddPostTypeToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :post_type, :string, default: "care_request", null: false # "care_request", "pet_tip", "general"
    add_index :posts, :post_type
    add_index :posts, [:status, :visibility]
  end
end
```

### 2.2. Create `bookings` Table (Offers & Booking Lifecycle)
```ruby
class CreateBookings < ActiveRecord::Migration[7.2]
  def change
    create_table :bookings do |t|
      t.references :post, null: false, foreign_key: true, index: true
      t.references :owner, null: false, foreign_key: { to_table: :accounts }
      t.references :sitter, null: false, foreign_key: { to_table: :accounts }
      t.decimal :proposed_price, precision: 8, scale: 2, null: false
      t.decimal :agreed_price, precision: 8, scale: 2
      t.text :message
      t.string :status, default: "pending", null: false # "pending", "confirmed", "in_progress", "settled", "declined", "cancelled"
      t.datetime :accepted_at
      t.datetime :completed_at

      t.timestamps
    end

    add_index :bookings, [:post_id, :sitter_id]
    add_index :bookings, :status
  end
end
```

---

## 3. Domain Models & Scopes

### 3.1. `Post` Search Scopes (`app/models/post.rb`)
```ruby
class Post < ApplicationRecord
  scope :publicly_visible, -> { where(visibility: "public") }
  scope :open_for_offers,  -> { where(status: "open") }
  
  # Search & Filter Scopes
  scope :by_service, ->(service) {
    return all if service.blank?
    joins(:care_tasks).where(care_tasks: { service_type: service }).distinct
  }

  scope :by_place_type, ->(place) {
    return all if place.blank?
    where(place_type: place)
  }

  scope :by_date_range, ->(start_d, end_d) {
    query = all
    query = query.where("start_date >= ?", start_d) if start_d.present?
    query = query.where("end_date <= ?", end_d)     if end_d.present?
    query
  }

  scope :max_price, ->(max_p) {
    return all if max_p.blank?
    where("quoted_price <= ?", max_p)
  }

  def self.filter_feed(params)
    publicly_visible
      .open_for_offers
      .by_service(params[:service_type])
      .by_place_type(params[:place_type])
      .by_date_range(params[:start_date], params[:end_date])
      .max_price(params[:max_price])
      .order(created_at: :desc)
  end
end
```

### 3.2. `Booking` Model (`app/models/booking.rb`)
- Associations:
  - `belongs_to :post`
  - `belongs_to :owner, class_name: "Account"`
  - `belongs_to :sitter, class_name: "Account"`
- Enums:
  - `status`: `{ pending: "pending", confirmed: "confirmed", in_progress: "in_progress", settled: "settled", declined: "declined", cancelled: "cancelled" }`
- Validations:
  - `proposed_price`: numericality greater than 0.
  - `validate :sitter_cannot_be_post_owner`
  - `validate :post_must_be_open_to_receive_offers`, on: :create
  - `validate :only_one_pending_offer_per_sitter_per_post`, on: :create
- State Transitions:
  - `accept!(agreed_amount = nil)`:
    - Sets `agreed_price = agreed_amount || proposed_price`
    - Sets `status = "confirmed"`
    - Sets `accepted_at = Time.current`
    - Updates associated `post.update!(status: "booked")`
    - Rejects other pending offers on the same post (`post.bookings.pending.where.not(id: id).update_all(status: "declined")`)

---

## 4. Controllers & Routing

### 4.1. Routes (`config/routes.rb`)
```ruby
Rails.application.routes.draw do
  # Public Explore Feeds & Profiles
  get "/feed", to: "feeds#index", as: :public_feed
  resources :sitters, only: [:index, :show]

  # Care Posts & Nested Booking Offers
  resources :posts do
    resources :bookings, only: [:create]
  end

  # Booking Management
  resources :bookings, only: [:index, :show] do
    member do
      patch :accept
      patch :decline
    end
  end
end
```

### 4.2. `FeedsController` (`app/controllers/feeds_controller.rb`)
- Renders the public feed of open posts.
- Supports Turbo Frame requests for instantaneous filter updates:
  ```ruby
  def index
    @posts = Post.filter_feed(params)
    respond_to do |format|
      format.html
      format.turbo_stream
    end
  end
  ```

### 4.3. `BookingsController` (`app/controllers/bookings_controller.rb`)
- `create`: Allows a logged-in sitter to submit an offer with proposed price and note.
- `accept`: Pundit-authorized action (`BookingPolicy#accept?` requires `user == record.owner`). Executes `booking.accept!` within a database transaction.
- `decline`: Rejects the offer and sets `status = "declined"`.

---

## 5. Hotwire Turbo Views

### 5.1. Filterable Feed View (`app/views/feeds/index.html.erb`)
```html
<div class="container py-4">
  <div class="row">
    <!-- Filter Sidebar -->
    <div class="col-md-3">
      <div class="card p-3 shadow-sm mb-4">
        <h5 class="card-title">Filter Care Requests</h5>
        <%= form_with url: public_feed_path, method: :get, data: { turbo_frame: "posts_feed", turbo_action: "advance" } do |f| %>
          <div class="mb-3">
            <%= f.label :service_type, "Service Required", class: "form-label" %>
            <%= f.select :service_type, CareTask.service_types.keys.map { |k| [k.humanize, k] }, { include_blank: "All Services" }, class: "form-select", onchange: "this.form.requestSubmit()" %>
          </div>
          <div class="mb-3">
            <%= f.label :place_type, "Location Type", class: "form-label" %>
            <%= f.select :place_type, Post.place_types.keys.map { |k| [k.humanize, k] }, { include_blank: "Any Location" }, class: "form-select", onchange: "this.form.requestSubmit()" %>
          </div>
          <div class="mb-3">
            <%= f.label :max_price, "Max Quoted Price ($)", class: "form-label" %>
            <%= f.number_field :max_price, class: "form-control", placeholder: "e.g. 150", oninput: "this.form.requestSubmit()" %>
          </div>
          <%= link_to "Clear Filters", public_feed_path, class: "btn btn-outline-secondary btn-sm w-100", data: { turbo_frame: "posts_feed" } %>
        <% end %>
      </div>
    </div>

    <!-- Feed Results Frame -->
    <div class="col-md-9">
      <%= turbo_frame_tag "posts_feed" do %>
        <% if @posts.any? %>
          <div class="row row-cols-1 row-cols-lg-2 g-3">
            <%= render partial: "posts/feed_card", collection: @posts, as: :post %>
          </div>
        <% else %>
          <div class="alert alert-info">
            No active care requests found matching your filters.
          </div>
        <% end %>
      <% end %>
    </div>
  </div>
</div>
```

### 5.2. Post Details & Offer Submission (`app/views/posts/show.html.erb`)
- Displays all care task specifications (frequencies, durations, overnight badges).
- Displays assigned pets and emergency routine instructions.
- If current user is a sitter and post is open:
  - Form to submit an offer: Proposed price input (defaults to `post.quoted_price`), message field, and "Submit Care Offer" button.
- If current user is the owner:
  - Displays list of received offers with applicant ratings, proposed prices, and "Accept Offer" / "Decline" buttons.

---

## 6. Oral Exam Demonstration Script

1. **Step 1 (Owner Perspective):** Owner logs in, navigates to "Create Care Post", enters 3-day vacation for Mowgli, adds daily feeding and walking tasks, sets quoted price at \$120, and publishes as "Public".
2. **Step 2 (Sitter Perspective):** Sitter logs in, visits `/feed`, filters by "Dog Walking", sees Mowgli's request, inspects details, and submits an offer with proposed price of \$100 and a friendly note.
3. **Step 3 (Owner Review & Acceptance):** Owner receives offer alert, views offer list on post, clicks "Accept Offer".
4. **Step 4 (Verification of End-to-End State):**
   - Booking state moves to `confirmed`.
   - Post status moves to `booked`.
   - Agreed price is locked permanently at \$100.
   - Sitter and owner both see confirmed booking on their respective dashboards.

---

## 7. Verification & Acceptance Testing Strategy

### 7.1. Cucumber Scenarios
1. `features/public_feed.feature`:
   - Happy Path: Browse open public posts $\rightarrow$ cards show pet names, dates, services, and quoted price.
   - Visibility Isolation: Private posts do not appear on the public feed.
2. `features/service_filtering.feature`:
   - Happy Path: Sitter filters feed by "Dog Walking" $\rightarrow$ only walking requests returned.
   - Empty State: Filter with no matching criteria $\rightarrow$ displays "No active care requests found".
3. `features/booking_flow.feature`:
   - Happy Path: Sitter submits offer $\rightarrow$ owner accepts $\rightarrow$ booking transitions to `confirmed`, agreed price locked.
   - Decline Path: Owner declines offer $\rightarrow$ offer marked `declined`, post remains open.

### 7.2. RSpec Specs
- `spec/models/booking_spec.rb`: State transitions, price validation, owner $\neq$ sitter validation.
- `spec/requests/feeds_spec.rb`: Turbo Frame responses and query filtering performance (< 100ms).
- `spec/policies/booking_policy_spec.rb`: Ensures only the post owner can accept or decline offers.

---

## 8. Team Work Allocation (Sprint 3)

```mermaid
flowchart TD
    subgraph Dev1["Dev 1 (Lead: Public Profiles & Feeds)"]
        D1_1["Public Feeds Controller & Views"]
        D1_2["Sitter Public Profile Show Page"]
        D1_3["Feed Card Component & Layout"]
        D1_4["Cucumber Steps for Public Feeds"]
    end

    subgraph Dev2["Dev 2 (Lead: Search & Turbo Frames)"]
        D2_1["Post Search Scopes (Service, Place, Price)"]
        D2_2["Turbo Frame Filter Sidebar"]
        D2_3["Performance Query Optimization & Indexing"]
        D2_4["RSpec Filtering Query Specs"]
    end

    subgraph Dev3["Dev 3 (Lead: Booking Engine & Oral Exam Prep)"]
        D3_1["Booking Model & State Machine"]
        D3_2["Offer Submission & Acceptance Endpoints"]
        D3_3["Locked Agreed Price Business Logic"]
        D3_4["Oral Exam Demo Seeds & End-to-End Verification"]
    end
```

---

## 9. Sprint 3 Definition of Done Checklist

- [ ] All Cucumber feature files pass cleanly (`public_feed.feature`, `service_filtering.feature`, `booking_flow.feature`).
- [ ] RSpec test suite passes with 0 failures.
- [ ] End-to-end single service booking workflow verified working in browser and Heroku staging.
- [ ] Oral exam demonstration script rehearsed with reproducible seed dataset.
- [ ] Release tag `v3.0` published on GitLab/GitHub.
