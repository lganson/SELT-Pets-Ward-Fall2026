# Sprint 5 Implementation Plan: AI Chatbot, Fast Condensed Views, External Pet API & Teardown

> **Sprint Duration:** Dec 7 – Dec 11 (Week 5)  
> **Milestone Goal:** Integrate an interactive AI pet tips assistant with a 1-click Tip-to-Post pipeline, implement sub-second condensed filterable views with on-brand theme customization, connect an external live pet adoption/breed API, and construct the automated database teardown script for the final project delivery and presentation.  
> **Deliverables Covered:** Requirement 6a-c, Requirement 7a (7a.i), Requirement 11a-d, Final Application Teardown & Database Destruction.  
> **Reference Architecture:** `Planning/project_planning.md` (Sections 3.7, 5, 6, 8.3, 8.5) & `Planning/system_design_and_gem_decisions.md`.

---

## 1. User Stories & Acceptance Scope

| Story ID | Story Title | Target Deliverable | Est. Points | Primary Owner |
| :--- | :--- | :--- | :--- | :--- |
| **S5-US1** | AI Chatbot for Pet Care Tips & 1-Click Tip-to-Post Pipeline | Req 7a, 7a.i | 5 pts | Dev 3 |
| **S5-US2** | Condensed Filterable Views & Sub-Second Mobile Navigation | Req 6a, 6b, 6c | 3 pts | Dev 2 |
| **S5-US3** | External Pet Data API (Adoption & Breed Intel) & Post Images | Req 11b, 11c | 3 pts | Dev 3 |
| **S5-US4** | Shared Pet Profile Management & Brand Theme Switcher | Req 11a, 11d | 3 pts | Dev 1 |
| **S5-OPS** | Automated Clean Database Destruction Script & Final Retrospective | Final Deliverable | 2 pts | All Devs |

---

## 2. AI Assistant Architecture (Gemini API + Offline Fallback)

### 2.1. AI Service Client (`app/services/ai_chatbot_service.rb`)
- Leverages `Faraday` to query Google Gemini API.
- Implements resilient offline fallback ensuring 100% demo uptime and passing test suite even without external network access or when API keys are not supplied.

```ruby
class AiChatbotService
  GEMINI_ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent"

  CANNED_PET_TIPS = {
    "thunderstorm" => "To help anxious pets during thunderstorms: 1. Create a dark, cozy safe zone (like an interior closet). 2. Use a snug anxiety vest. 3. Play white noise or gentle classical music. 4. Never punish fear-based behavior.",
    "puppy" => "Puppy feeding guidelines: Puppies aged 6-12 weeks require 3 to 4 meals a day of balanced puppy formula. Always provide fresh water and schedule potty breaks 15 minutes after each meal.",
    "routine" => "Daily routines for dogs: Consistency is vital. Aim for morning bathroom/walk, midday enrichment/playtime, evening meal, and a calm bedtime routine in their designated sleeping space."
  }.freeze

  def self.ask(query)
    new.ask(query)
  end

  def ask(query)
    api_key = ENV["GEMINI_API_KEY"]
    return fallback_response(query) if api_key.blank?

    response = Faraday.post("#{GEMINI_ENDPOINT}?key=#{api_key}", {
      contents: [{
        parts: [{
          text: "You are Pets-Ward AI, a compassionate veterinary and pet care expert. Provide practical, concise tips (under 120 words) for the following pet question:\n#{query}"
        }]
      }]
    }.to_json, "Content-Type" => "application/json")

    if response.success?
      body = JSON.parse(response.body)
      body.dig("candidates", 0, "content", "parts", 0, "text") || fallback_response(query)
    else
      fallback_response(query)
    end
  rescue StandardError => e
    Rails.logger.warn("AI Chatbot API error: #{e.message}. Using fallback.")
    fallback_response(query)
  end

  private

  def fallback_response(query)
    matched = CANNED_PET_TIPS.find { |keyword, _| query.to_s.downcase.include?(keyword) }
    matched ? matched.last : "Here is general Pets-Ward advice: Ensure plenty of fresh water, regular exercise, consistent feeding schedules, and consult a licensed veterinarian for acute health symptoms."
  end
end
```

### 2.2. One-Click Tip-to-Post Pipeline
- The AI Chatbot UI provides a button: **"Convert to Community Pet Tip Post"**.
- Stimulus controller captures the AI answer text and redirects to `new_post_path` with pre-filled params:
  - `post_type`: `"pet_tip"`
  - `title`: `"AI Pet Care Tip: [Query Summary]"`
  - `description`: `[AI Generated Response]`
  - `visibility`: `"public"`
- User can immediately review, edit the text, and publish it to the community feed.

---

## 3. Database Schema & Expansions

### 3.1. `pet_collaborations` Table (Shared Pet Profiles - Req 11a)
```ruby
class CreatePetCollaborations < ActiveRecord::Migration[7.2]
  def change
    create_table :pet_collaborations do |t|
      t.references :pet, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true
      t.string :role, default: "co_owner", null: false # "co_owner", "caretaker"

      t.timestamps
    end

    add_index :pet_collaborations, [:pet_id, :account_id], unique: true
  end
end
```

### 3.2. Post Hero Image Attachment (Req 11b)
- Uses Rails Active Storage:
  ```ruby
  class Post < ApplicationRecord
    has_one_attached :image
  end
  ```

---

## 4. Condensed Views & Low-Latency Navigation (Req 6a-c)

### 4.1. Condensed Compact Feed (`app/views/feeds/condensed.html.erb`)
- Optimized condensed tabular and card view for quick scanning:
  - Columns: Pet | Duration | Place | Services | Quoted Rate | Status | Action.
  - Response time target: < 250ms via eager loading:
    ```ruby
    @posts = Post.includes(:pets, :care_tasks, :user).publicly_visible.limit(30)
    ```

### 4.2. On-Brand Templates & Visual Customization (Req 11d)
- Dynamic theme switcher in user preferences:
  - **Themes:** `Classic Ward` (Teal/Emerald), `Playful Pup` (Warm Amber/Indigo), `Modern Minimal` (Slate/Dark).
  - Implemented using CSS custom properties (`data-theme="playful"`) stored in user session or local storage with zero server overhead.

---

## 5. External Pet Data API Client (Req 11c)

### 5.1. `PetApiClient` (`app/services/pet_api_client.rb`)
- Fetches live breed characteristics, temperament, and adoption listings from TheDogAPI / TheCatAPI / Petfinder API.
- Caches responses for 24 hours using `Rails.cache.fetch("pet_api_events", expires_in: 24.hours)`.
- If external API is unreachable, serves packaged JSON fixture (`db/fixtures/external_pet_events.json`).

---

## 6. Application Teardown & Clean Database Destruction

### 6.1. Teardown Rake Task (`lib/tasks/teardown.rake`)
Course deliverable mandate: *"As part of the final deliverable, it will be expected for the application to be deleted and its database destroyed."*

```ruby
namespace :db do
  desc "Cleanly teardown application data and destroy database for final course delivery"
  task teardown_and_destroy: :environment do
    puts "\n========================================================"
    puts "  PETS-WARD: FINAL PROJECT TEARDOWN & DATA SANITATION"
    puts "========================================================"

    # 1. Purge Active Storage Blobs & Attachments
    puts "1. Purging Active Storage attachments and files..."
    ActiveStorage::Attachment.all.find_each(&:purge)
    ActiveStorage::Blob.all.find_each(&:purge)
    puts "   -> Active Storage purged."

    # 2. Delete All Relational Data in Cascade
    puts "2. Deleting application domain records..."
    Review.delete_all
    PaymentTransaction.delete_all
    TaskExecution.delete_all
    Booking.delete_all
    CareTask.delete_all
    PostPet.delete_all
    Comment.delete_all
    Post.delete_all
    PetCollaboration.delete_all
    Pet.delete_all
    PetOwnerProfile.delete_all
    PetSitterProfile.delete_all
    Friendship.delete_all
    User.delete_all
    puts "   -> All domain records destroyed."

    # 3. Drop Database Tables if permitted
    puts "3. Dropping database schema..."
    ActiveRecord::Base.connection.tables.each do |table|
      next if table == "schema_migrations" || table == "ar_internal_metadata"
      ActiveRecord::Base.connection.drop_table(table, cascade: true, if_exists: true)
    end
    puts "   -> All application tables successfully dropped."

    puts "\n========================================================"
    puts "  TEARDOWN COMPLETE: Application wiped cleanly."
    puts "========================================================\n"
  end
end
```

---

## 7. Verification & Acceptance Testing Strategy

### 7.1. Cucumber Scenarios
1. `features/ai_chatbot.feature`:
   - Happy Path: User queries chatbot for puppy feeding advice $\rightarrow$ returns actionable care tips.
   - Offline Path: External API offline $\rightarrow$ returns helpful curated fallback advice without error.
   - Post Pipeline: Click "Convert to Pet Tip Post" $\rightarrow$ opens pre-populated post form $\rightarrow$ publishes to community feed.
2. `features/condensed_views.feature`:
   - Happy Path: Navigate to condensed browse view $\rightarrow$ displays compact scan cards with all metadata; response latency < 300ms.
   - Mobile Nav: Responsive toggle exposes direct navigation links to Dashboard, Pets, Sitter Search, and AI Chat.
3. `features/external_pet_api.feature`:
   - Happy Path: Visit Pet Events tab $\rightarrow$ displays live breed and adoption information.
   - Fault Tolerance: API timeout $\rightarrow$ renders cached listings with non-intrusive notification.
4. `features/teardown.feature`:
   - Verification: Running `rails db:teardown_and_destroy` empties all user records and drops tables cleanly.

### 7.2. RSpec Specs
- `spec/services/ai_chatbot_service_spec.rb`: Tests WebMock stubbing, parsing, and canned fallback.
- `spec/services/pet_api_client_spec.rb`: Tests cache caching and fixture fallback.
- `spec/tasks/teardown_spec.rb`: Asserts record count is zero after teardown execution.

---

## 8. Team Work Allocation (Sprint 5)

```mermaid
flowchart TD
    subgraph Dev1["Dev 1 (Lead: Shared Pets & Theming)"]
        D1_1["Pet Collaborations (Shared Co-Owners)"]
        D1_2["Brand Customization Theme Switcher"]
        D1_3["Sprint Retrospective & Wiki Documentation"]
        D1_4["Cucumber Steps for Shared Pets"]
    end

    subgraph Dev2["Dev 2 (Lead: Condensed Views & Performance)"]
        D2_1["Condensed Filterable Browse View"]
        D2_2["Sub-Second Navigation Optimization"]
        D2_3["Mobile Responsive Layouts"]
        D2_4["Performance Benchmark Specs (< 500ms)"]
    end

    subgraph Dev3["Dev 3 (Lead: AI Chatbot, External API & Teardown)"]
        D3_1["AiChatbotService (Gemini + Fallback)"]
        D3_2["1-Click Tip-to-Post Pipeline"]
        D3_3["PetApiClient for Adoption & Breed Events"]
        D3_4["db:teardown_and_destroy Rake Task"]
    end
```

---

## 9. Sprint 5 Definition of Done Checklist

- [ ] All Cucumber feature files pass cleanly (`ai_chatbot.feature`, `condensed_views.feature`, `external_pet_api.feature`, `teardown.feature`).
- [ ] RSpec test suite passes with 100% success across all models, services, and policies.
- [ ] AI Chatbot works interactively in browser, including 1-click Tip-to-Post publishing.
- [ ] Condensed view responds in under 300ms.
- [ ] Clean database teardown script tested and verified functional.
- [ ] Release tags `v1.0`, `v2.0`, `v3.0`, `v4.0`, and `v5.0` created in Git repository.
- [ ] Final project presentation deck and wiki documentation finalized.
