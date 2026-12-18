# Sprint 4 Implementation Plan: Social Graph, Privacy, Task Timestamps, Simulated Payments & Reviews

> **Sprint Duration:** Nov 30 – Dec 4 (Week 4)  
> **Milestone Goal:** Implement the social graph (friend requests, friend-restricted posts/comments), caretaker task execution logging with verified timestamps, 3-stage price lifecycle with 100% simulated payment settlement (no real money), and post-booking reviews informing caretaker suitability.  
> **Deliverables Covered:** Requirement 5a-c, Requirement 9a-d (9d.i), Requirement 10a-c.  
> **Reference Architecture:** `Planning/project_planning.md` (Sections 3.4, 3.5, 3.6, 4, 5) & `Planning/system_design_and_gem_decisions.md`.

---

## 1. User Stories & Acceptance Scope

| Story ID | Story Title | Target Deliverable | Est. Points | Primary Owner |
| :--- | :--- | :--- | :--- | :--- |
| **S4-US1** | Friend Graph & Social Connections | Req 5a | 3 pts | Dev 1 |
| **S4-US2** | Post Comments & Privacy Restrictions (Friends Only) | Req 5b, 5c | 3 pts | Dev 1 |
| **S4-US3** | Caretaker Task Execution Logging with Timestamps & Photos | Req 10a, 10b | 5 pts | Dev 2 |
| **S4-US4** | 3-Stage Price Lifecycle & Simulated Payment Sandbox Service | Req 9a-d, 9d.i | 5 pts | Dev 3 |
| **S4-US5** | Post-Booking Reviews, Star Ratings & Sitter Suitability | Req 10c | 3 pts | Dev 1 |

---

## 2. Database Schema & Migrations

### 2.1. `friendships` Table
```ruby
class CreateFriendships < ActiveRecord::Migration[7.2]
  def change
    create_table :friendships do |t|
      t.references :account, null: false, foreign_key: true
      t.references :friend, null: false, foreign_key: { to_table: :accounts }
      t.string :status, default: "pending", null: false # "pending", "accepted", "declined"

      t.timestamps
    end

    add_index :friendships, [:account_id, :friend_id], unique: true
    add_index :friendships, :status
  end
end
```

### 2.2. `comments` Table
```ruby
class CreateComments < ActiveRecord::Migration[7.2]
  def change
    create_table :comments do |t|
      t.references :post, null: false, foreign_key: true, index: true
      t.references :account, null: false, foreign_key: true, index: true
      t.text :body, null: false
      t.string :visibility, default: "post_default", null: false # "post_default", "friends_only"

      t.timestamps
    end
  end
end
```

### 2.3. `task_executions` Table (Caretaker Completion Proofs)
```ruby
class CreateTaskExecutions < ActiveRecord::Migration[7.2]
  def change
    create_table :task_executions do |t|
      t.references :booking, null: false, foreign_key: true, index: true
      t.references :care_task, null: false, foreign_key: true, index: true
      t.datetime :performed_at, null: false
      t.text :notes

      t.timestamps
    end

    add_index :task_executions, [:booking_id, :care_task_id, :performed_at]
  end
end
```

### 2.4. `payment_transactions` Table (Simulated Sandbox Ledger)
```ruby
class CreatePaymentTransactions < ActiveRecord::Migration[7.2]
  def change
    create_table :payment_transactions do |t|
      t.references :booking, null: false, foreign_key: true, index: { unique: true }
      t.decimal :amount, precision: 8, scale: 2, null: false
      t.string :status, default: "settled", null: false # "settled", "refunded", "failed"
      t.string :simulated_ref_id, null: false
      t.datetime :settled_at, null: false

      t.timestamps
    end
  end
end
```

### 2.5. `reviews` Table (Post-Booking Trust)
```ruby
class CreateReviews < ActiveRecord::Migration[7.2]
  def change
    create_table :reviews do |t|
      t.references :booking, null: false, foreign_key: true, index: { unique: true }
      t.references :reviewer, null: false, foreign_key: { to_table: :accounts }
      t.references :reviewee, null: false, foreign_key: { to_table: :accounts }
      t.integer :rating, null: false # 1 to 5
      t.text :comments, null: false

      t.timestamps
    end

    add_index :reviews, :rating
  end
end
```

---

## 3. Domain Logic & Services

### 3.1. Social Graph & Friendship Model (`app/models/friendship.rb`)
- Bi-directional helper methods on `Account` (or `User`):
  ```ruby
  def friends
    friend_ids = Friendship.where(status: "accepted")
                           .where("account_id = ? OR friend_id = ?", id, id)
                           .pluck(:account_id, :friend_id)
                           .flatten.uniq - [id]
    Account.where(id: friend_ids)
  end

  def friends_with?(other_account)
    return false if other_account.nil? || other_account.id == id
    Friendship.where(status: "accepted")
              .where("(account_id = :me AND friend_id = :them) OR (account_id = :them AND friend_id = :me)", me: id, them: other_account.id)
              .exists?
  end
  ```

### 3.2. Privacy Policies (`app/policies/post_policy.rb` & `comment_policy.rb`)
- `PostPolicy#show?`:
  ```ruby
  def show?
    return true if record.visibility == "public"
    return true if user && record.account_id == user.id
    return user.friends_with?(record.account) if record.visibility == "friends_only"
    false
  end
  ```
- Non-friends attempting to view `friends_only` posts receive `Pundit::NotAuthorizedError` (handled as HTTP 403 / "Access restricted to friends only").

### 3.3. Task Execution Logger (`app/models/task_execution.rb`)
- Belongs to `booking` and `care_task`.
- Has Active Storage attachment: `has_one_attached :proof_photo`.
- Validations:
  - `performed_at`: presence.
  - `validate :must_belong_to_active_booking`: booking must be `confirmed` or `in_progress`.
  - `validate :performed_by_assigned_sitter`: only the booking's sitter can record task execution.

### 3.4. Simulated Payment Gateway Service (`app/services/simulated_payment_gateway.rb`)
- **Strict Compliance:** Zero real money, zero external credit card APIs.
- Flow:
  1. Validates booking state is ready for settlement (must have at least one execution per mandatory care task, or owner confirms waiver).
  2. Generates unique mock reference: `"SIM-PAY-#{SecureRandom.hex(6).upcase}"`.
  3. Creates `PaymentTransaction` record:
     ```ruby
     transaction = booking.create_payment_transaction!(
       amount: booking.agreed_price,
       status: "settled",
       simulated_ref_id: "SIM-PAY-#{SecureRandom.hex(6).upcase}",
       settled_at: Time.current
     )
     ```
  4. Updates booking status to `settled` and sets `completed_at: Time.current`.

### 3.5. Review Engine & Aggregate Reputation (`app/models/review.rb`)
- Belongs to `booking`, `reviewer`, `reviewee`.
- Validations:
  - `rating`: inclusion in `1..5`.
  - `comments`: presence, length: 5..1000.
  - `validate :booking_must_be_settled`: cannot review until simulated payment has settled.
- Callback:
  - `after_save :recalculate_sitter_rating`
  ```ruby
  def recalculate_sitter_rating
    if reviewee.pet_sitter_profile.present?
      avg = Review.where(reviewee_id: reviewee_id).average(:rating).to_f
      reviewee.pet_sitter_profile.update!(average_rating: avg.round(2))
    end
  end
  ```

---

## 4. Hotwire UI Components

### 4.1. Owner Live Task Execution Dashboard (`app/views/bookings/show.html.erb`)
- Progress bar displaying completed vs required daily tasks.
- Timeline stream:
  - Each task execution shows timestamp (e.g. `Nov 21, 2026 at 8:15 AM`), caretaker note, and proof thumbnail photo.
  - Green checkmark for completed tasks; amber clock for pending tasks.

### 4.2. Caretaker Task Logging Modal / Inline Form
- Sitter clicks "Mark Completed" next to "Morning Walk (30m)".
- Form prompts for optional note and photo upload.
- Upon submission, appends to the timeline via Turbo Streams without full reload.

### 4.3. Simulated Settlement Screen (`app/views/bookings/_settlement_modal.html.erb`)
- Financial breakdown:
  - Quoted Price: `$180.00`
  - Agreed Price: `$160.00`
  - Settled Amount: `$160.00 (Simulated)`
- Button: "Complete & Settle Simulated Payment" $\rightarrow$ triggers `SimulatedPaymentGateway`.
- Badges the booking with `Settled (Simulated)`.

---

## 5. Verification & Acceptance Testing Strategy

### 5.1. Cucumber Scenarios
1. `features/friendships.feature`:
   - Happy Path: Alice sends friend request to Bob; Bob accepts $\rightarrow$ both appear on each other's friend lists.
   - Self-Friend Sad Path: Cannot send friend request to oneself.
2. `features/comments_restrictions.feature`:
   - Happy Path: Friend comments on Alice's "Friends Only" post $\rightarrow$ comment saved and visible to Alice and friend.
   - Sad Path: Non-friend attempts access $\rightarrow$ "Access restricted to friends only" (HTTP 403).
3. `features/task_execution.feature`:
   - Happy Path: Caretaker logs morning walk with note $\rightarrow$ task execution saved with timestamp; owner sees live update.
   - Unauthorized Sad Path: Non-assigned user attempts to log task $\rightarrow$ 403 Forbidden.
4. `features/simulated_settlement.feature`:
   - Happy Path: Settle payment after tasks done $\rightarrow$ simulated transaction logged, booking status moves to `settled`.
   - Incomplete Sad Path: Attempting to settle payment while mandatory tasks are pending $\rightarrow$ blocked with validation message.
5. `features/reviews.feature`:
   - Happy Path: Owner reviews sitter after settlement with 5 stars $\rightarrow$ review saved; sitter's profile rating recalculated.
   - Unfinished Sad Path: Attempting to review an in-progress booking $\rightarrow$ blocked.

### 5.2. RSpec Specs
- `spec/models/friendship_spec.rb`: Bidirectional relationship queries and validations.
- `spec/services/simulated_payment_gateway_spec.rb`: Enforces zero real money, generates simulated reference IDs, locks settled price.
- `spec/models/review_spec.rb`: Rating range validations and sitter average calculation.
- `spec/policies/post_policy_spec.rb`: Friends-only visibility matrix.

---

## 6. Team Work Allocation (Sprint 4)

```mermaid
flowchart TD
    subgraph Dev1["Dev 1 (Lead: Social, Privacy & Reviews)"]
        D1_1["Friendship Model & Requests Controller"]
        D1_2["Comments Model & Privacy Filtering"]
        D1_3["Review Model & Sitter Rating Recalculator"]
        D1_4["Cucumber Steps for Friends & Reviews"]
    end

    subgraph Dev2["Dev 2 (Lead: Task Execution & Owner Dashboard)"]
        D2_1["TaskExecution Model & Validations"]
        D2_2["Active Storage Proof Photo Attachment"]
        D2_3["Live Owner Progress Timeline (Turbo Streams)"]
        D2_4["RSpec & Cucumber Task Execution Specs"]
    end

    subgraph Dev3["Dev 3 (Lead: Transactions & Simulated Payment)"]
        D3_1["SimulatedPaymentGateway Service"]
        D3_2["PaymentTransaction Model & Audit Records"]
        D3_3["3-Stage Price Lifecycle Enforcement"]
        D3_4["Settlement Incomplete Guard Validations"]
    end
```

---

## 7. Sprint 4 Definition of Done Checklist

- [ ] All 5 Cucumber feature files pass cleanly (`friendships.feature`, `comments_restrictions.feature`, `task_execution.feature`, `simulated_settlement.feature`, `reviews.feature`).
- [ ] RSpec test suite passes with 100% green coverage.
- [ ] Strict simulated payment constraint (Req 9d.i) verified: 0 real monetary endpoints, simulated ledger operating cleanly.
- [ ] Caretaker task execution with photo upload and immutable timestamp verified end-to-end.
- [ ] Release tag `v4.0` published on GitLab/GitHub.
