# Pets-Ward: Project Architecture & System Design Specification

> **Project:** Pets-Ward Pet Sitting & Services Web Application  
> **Team Size:** 3 Developers  
> **Timeline:** 6 Weeks (5 Sprints)  
> **Target Framework:** Ruby on Rails 7.2 (Ruby 3.4, PostgreSQL, Hotwire / Turbo & Stimulus)  
> **Tracking:** GitLab Issues using `.gitlab/issue_templates/default.md`  
> **Live Site:** https://pets-ward-team3-ee3eddeaedf2.herokuapp.com/ (deployed in Sprint 1)  

---

## 1. Executive Summary & Problem Scope

**Pets-Ward** is a web platform connecting pet owners with trusted caretakers and pet sitters. Unlike simple classified boards or single-event appointment apps, Pets-Ward centers around **span-of-time care requests** (e.g. a 3-day vacation or multi-day business trip) requiring recurring, structured care routines:
- **Anchor Scenario:** A 3-day vacation where an owner's pet requires feeding twice a day, a walk once a day (30 mins), quality playtime once a day (20 mins), and overnight stay care with bedtime routines.
- **Key Operational Flow:**
  1. Care Request Creation (date ranges, recurring tasks, duration, location).
  2. Negotiation & Pricing (quoted price $\rightarrow$ agreed price upon offer acceptance $\rightarrow$ settled payment upon completion).
  3. Strict Simulated Payment: Fully sandboxed simulated financial settlement (zero real money).
  4. Execution & Trust: Caretaker timestamps and logs completed tasks with notes/photos; owners monitor progress; post-booking reviews build trust.
  5. Community & AI: Friends share recommendations and restricted posts; an integrated AI chatbot provides pet care tips that can be turned into posts.

### 1.1. Multi-Stakeholder Ecosystem Analysis
To deliver complete value and ensure user stories address all necessary viewpoints, the system models three distinct stakeholder tiers:
1. **Pet Owners (Consumers):**
   * *Needs:* Personalization, profile saving, fine-grained personal detail privacy (phone/address/email visibility), multi-pet registration with medical/routine instructions, custom multi-day care requests, and real-time oversight of task completion.
   * *Why Account Creation Matters:* Account creation is specifically required for *identity personalization and preference saving*; visitors can browse public content, but an account unlocks private care coordination.
2. **Pet Sitters & Commercial Service Providers / Boarding Facilities (Businesses):**
   * *Needs:* Professional profiles showcasing credentials, service radius/areas, supported service types (walking, feeding, grooming, overnight care), ability to update service offerings over time or deactivate profiles when unavailable, and clear quoted/agreed pricing structures.
   * *Business Scope:* Accommodates both independent local caretakers and commercial boarding facilities (place types: *Owner's Home*, *Caretaker's Home*, or *Boarding Facility*).
3. **Developers & System Administrators (Platform Team):**
   * *Needs:* Continuous deployment via GitLab CI/CD to Heroku, `/up` health checks, fail-fast configuration checks on production boot, line/branch test coverage reporting at sprint boundaries, reproducible seed data, and strict IDOR/authorization boundaries.

### 1.2. System Timing & Operational Lifecycles (Minus Persistence)
Beyond data storage, Pets-Ward defines clear operational timings and execution rhythms:
- **Session Lifecycles:** 14-day persistent Remember Me session lifetime via BCrypt token digests and HTTP-only signed cookies. Immediate session clearance upon explicit logout. Expired sessions prompt a clear "Your session has expired" redirect.
- **Care Request Lifecycles:** Span-of-time requests bounded by start and end calendar dates (`start_date` to `end_date`). Within each day, tasks operate on frequency counts (`recurrences_per_day`) and discrete estimated durations (`duration_minutes`).
- **Response & Latency Performance:** Sub-second server rendering enabled by Hotwire Turbo Frames and Turbo Streams; indexed database queries (<50ms execution); fast-failing production boot checks (<1s environment validation).
- **Task Logging Timestamps:** When a caretaker marks a care task completed, the system writes an immutable server timestamp (`performed_at`) ensuring an audit trail for the pet owner.
- **Financial Negotiation Lifecycles:** Three-phase pricing lifecycle: Owner Quoted Price $\rightarrow$ Caretaker Offered Price $\rightarrow$ Agreed Price locked upon booking confirmation $\rightarrow$ Mock Settled Payment upon care completion.

---

## 2. High-Level System Architecture

The application is architected around Rails 7.2's modern stack, emphasizing server-rendered HTML enhanced by Hotwire (Turbo + Stimulus) for sub-second responsive views without the maintenance overhead of a disconnected SPA.

```mermaid
flowchart TD
    subgraph ClientLayer["Frontend & Client Layer (Hotwire)"]
        Browser["Desktop & Mobile Browser"]
        Turbo["Turbo Drive & Frames (Fast filterable feeds)"]
        Stimulus["Stimulus Controllers (Dynamic task forms, AI chat widget)"]
    end

    subgraph AppLayer["Rails 7.2 Application Core"]
        Router["Rails Router & Middleware"]
        AuthModule["Auth & Session Manager (Rememberable)"]
        Pundit["Pundit Authorization (Privacy & Roles)"]

        subgraph CoreServices["Domain Services & Controllers"]
            AccountCtrl["Accounts & Profiles Controller"]
            PetCtrl["Pet Catalog & Routine Controller"]
            PostCtrl["Care Posts & Scheduling Engine"]
            BookingCtrl["Booking & Negotiation Engine"]
            TaskLogger["Task Execution & Proof Logger"]
            SimPayment["Simulated Payment Sandbox Service"]
            SocialCtrl["Friends & Comments Engine"]
            AiService["AI Chatbot & Tips Generator (LLM Client)"]
        end
    end

    subgraph DataStorage["Data & Storage Tier"]
        PG[("PostgreSQL Database")]
        ActiveStorage[("Active Storage (Pet Photos & Task Proofs)")]
    end

    subgraph ExternalServices["External Integrations"]
        Heroku["Heroku PaaS Deployment (Live & Auto-CI)"]
        LLM["AI Provider API (Gemini / Claude / OpenAI)"]
        PetAPI["External Pet Events / Adoption API"]
    end

    Browser --> Turbo & Stimulus
    Turbo & Stimulus --> Router
    Router --> AuthModule --> Pundit
    Pundit --> CoreServices

    CoreServices --> PG
    CoreServices --> ActiveStorage
    AiService --> LLM
    CoreServices --> PetAPI
    AppLayer -.-> Heroku
```

---

## 3. Core Subsystems & Domain Breakdown

### 3.1. Accounts, Identity, and Profiles (Deliverables 1 & 2)
- **Unified Identity (`Account`):** A single user account holds secure authentication credentials, contact information, session tokens, and privacy preferences. The model and database table are named `Account` / `accounts` (with a backward-compatibility alias `User = Account`).
- **Composable Profile Roles:** Users can act as **Pet Owners**, **Pet Caretakers**, or **Both** without needing multiple logins:
  - `PetOwnerProfile`: Owned pets (`has_many :pets, dependent: :destroy`), authored care requests (`has_many :posts, dependent: :destroy`).
  - `CaretakerProfile`: Bio, services offered, area, availability calendar, and aggregate rating.
  - **Profile Lifecycle:** Users can set up, edit (update bio, services offered, area), and deactivate/remove profile roles as their service capacity changes.
- **Session Security & Privacy Tiers:**
  - 14-day Remember Me session persistence via signed HTTP-only cookies and BCrypt digest tokens (Deliverable 1c).
  - Account-wide privacy tiers (`standard`, `strict`, `public`) combined with granular per-detail privacy controls (`phone_privacy`, `address_privacy`, `email_privacy` each settable to `public`, `friends_only`, or `private`, defaulting to `private`).
  - Strict IDOR isolation on `/account` (owner-only access), with separate read-only `/public_profiles/:id` endpoint for external visitors viewing public details.

### 3.2. Pet Profiles & Routine Templates (Deliverables 2 & 8)
- A pet profile (`Pet`) belongs directly to a `PetOwnerProfile` (`pet_owner_profile_id`), which in turn belongs to an `Account`.
- Stores pet name, species, breed, age (validated $\ge 0$), and multi-line care notes (formatted with `simple_format`).
- **UI Container Packaging:** Pet items are displayed in structured visual cards (with borders, headers, and metadata badges) rather than unboxed lists to support multi-pet readability as owners add more animals.
- Only the owning pet owner can view, edit, or delete a pet; external visitors are turned away with authorization alerts.

### 3.3. Care Requests & Schedule Engine (Deliverables 3, 4, 8)
- **Span-of-Time Request (`Post`):**
  - Belongs directly to `PetOwnerProfile` (`pet_owner_profile_id`).
  - Associated with one or more owned pets via the `PostPet` (`post_pets`) join table with unique compound index on `(post_id, pet_id)`.
  - Default visibility is `private` (accessible only to the owning pet owner; external visitors receive a "Post not found" 404).
  - **Date Range (Sprint 2):** Defined by `start_date` and `end_date` (spanning multiple days).
  - **Place (Sprint 2):** Categorized as *Owner's Home*, *Caretaker's Home*, or *Boarding Facility*.
  - **Post Types:** Care request vs Pet tip post vs Status update.
  - **UI Containers:** Posts are rendered in card components highlighting duration badges, assigned pets, location, and daily routines.
- **Care Tasks (`CareTask` - Sprint 2):**
  - Concrete tasks required during the span: Walk, Feeding, Playtime/Quality Time, Medication, Grooming, Overnight Stay.
  - **Recurrence:** Number of times per day (e.g. 2x/day).
  - **Duration:** Estimated minutes per occurrence (e.g. 20 min walk).
  - **Priority:** Designated as *Mandatory* or *Nice-to-Have*.
  - **Overnight Care Flag:** Explicitly marked to distinguish overnight stays from daytime check-ins.

### 3.4. Booking, Negotiation & Simulated Payment (Deliverable 9)
- **3-Stage Financial State Machine:**
  ```mermaid
  stateDiagram-v2
      [*] --> Quoted: Owner publishes Post with Quoted Price
      Quoted --> Offered: Sitter submits offer / Owner invites Sitter
      Offered --> Agreed: Terms & Price accepted (Agreed Price locked)
      Agreed --> InProgress: Care span begins & tasks logged
      InProgress --> Settled: Care concluded & Payment Settled (Simulated)
      Settled --> Reviewed: Owner & Sitter leave mutual reviews
  ```
- **Simulated Payment Gateway:**
  - A mock ledger service tracking `Transaction` records with simulated funds/tokens.
  - Absolute enforcement of **zero real currency / no credit card gateways** to comply with project safety rules.

### 3.5. Task Execution, Verification & Trust (Deliverable 10)
- **Task Logging (`TaskExecution`):**
  - When care is active, the caretaker marks each recurring task as performed.
  - Records an immutable `performed_at` timestamp, optional caretaker notes, and optional photo attachment (via Active Storage).
- **Owner Dashboard:** Owners view a real-time progress timeline of completed vs pending daily tasks.
- **Reputation & Review System:**
  - Star rating (1-5) and written feedback linked directly to a completed booking.
  - Verified reviews directly inform search relevance and sitter suitability.

### 3.6. Social Collaboration & Privacy Restrictions (Deliverable 5)
- **Friend Graph (`Friendship`):** Bi-directional friendship tracking between users.
- **Visibility Restrictions:**
  - Posts and comments can be set to `Public`, `Friends Only`, or `Private / Draft`.
- **Friend Recommendations:** Pet owners can tag and recommend trusted sitters on friends' posts; notifications alert users when a recommended sitter is tagged.

### 3.7. AI Integration & Pet Tips (Deliverable 7)
- **Chatbot Assistant:**
  - Dedicated interactive modal or page where users query an LLM for pet advice, behavioral tips, and care recommendations.
- **One-Click Post Transformation:**
  - Users can select the AI's response, edit the generated advice in a pre-filled form, and publish it as a **Pet Tips Post** to the community feed.

---

## 4. Entity-Relationship Data Model

The following diagram represents the core relational database schema (incorporating Sprint 1 deliverables and Sprint 2+ domain targets):

```mermaid
erDiagram
    ACCOUNT ||--o| PET_OWNER_PROFILE : "has one (optional)"
    ACCOUNT ||--o| CARETAKER_PROFILE : "has one (optional)"
    PET_OWNER_PROFILE ||--o{ PET : "owns"
    PET_OWNER_PROFILE ||--o{ POST : "authors"
    POST ||--|{ POST_PET : "tags"
    PET ||--o{ POST_PET : "tagged in"
    ACCOUNT ||--o{ BOOKING : "participates (as owner/caretaker)"
    ACCOUNT ||--o{ FRIENDSHIP : "has"
    ACCOUNT ||--o{ COMMENT : "writes"

    POST ||--o{ CARE_TASK : "defines"
    POST ||--o| BOOKING : "fulfills"
    POST ||--o{ COMMENT : "receives"

    CARE_TASK ||--o{ TASK_EXECUTION : "tracks logged completions"
    BOOKING ||--o{ TASK_EXECUTION : "performed during"
    BOOKING ||--o| PAYMENT_TRANSACTION : "settles"
    BOOKING ||--o| REVIEW : "yields"

    ACCOUNT {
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
        datetime created_at
    }

    PET_OWNER_PROFILE {
        bigint id PK
        bigint account_id FK "unique"
    }

    CARETAKER_PROFILE {
        bigint id PK
        bigint account_id FK "unique"
        text bio
        string services_offered
        string area
    }

    PET {
        bigint id PK
        bigint pet_owner_profile_id FK "required"
        string name "required"
        string species "required"
        string breed
        integer age "min: 0"
        text care_notes
    }

    POST {
        bigint id PK
        bigint pet_owner_profile_id FK "required"
        string title "required"
        string visibility "default private"
        string post_type "Sprint 2"
        text description "Sprint 2"
        date start_date "Sprint 2"
        date end_date "Sprint 2"
        string place_type "Sprint 2"
        decimal quoted_price "Sprint 2"
    }

    POST_PET {
        bigint id PK
        bigint post_id FK "required"
        bigint pet_id FK "required"
    }

    CARE_TASK {
        bigint id PK
        bigint post_id FK "required"
        string service_type "required"
        integer recurrences_per_day "default 1"
        integer duration_minutes "default 15"
        boolean is_overnight "default false"
        boolean is_mandatory "default true"
        text instructions
    }

    BOOKING {
        bigint id PK
        bigint post_id FK
        bigint owner_id FK
        bigint sitter_id FK
        decimal agreed_price
        string status
        datetime accepted_at
        datetime completed_at
    }

    TASK_EXECUTION {
        bigint id PK
        bigint booking_id FK
        bigint care_task_id FK
        datetime performed_at
        text notes
        string photo_url
    }

    PAYMENT_TRANSACTION {
        bigint id PK
        bigint booking_id FK
        decimal amount
        string status
        string simulated_ref_id
        datetime settled_at
    }

    REVIEW {
        bigint id PK
        bigint booking_id FK
        bigint reviewer_id FK
        bigint reviewee_id FK
        integer rating
        text comments
    }

    FRIENDSHIP {
        bigint id PK
        bigint account_id FK
        bigint friend_id FK
        string status
    }

    COMMENT {
        bigint id PK
        bigint post_id FK
        bigint account_id FK
        text body
        string visibility
    }
```

---

## 5. Mapping Architecture to Deliverables Checklist

| Requirement | Deliverable Requirement | Architectural Component |
| :--- | :--- | :--- |
| **1a-d** | User Account, Login/Logout, Session Expiry, Security Tiers | Rails Auth / `has_secure_password`, Rememberable Cookies (`remember_token_digest`), granular per-detail privacy selects |
| **2a-b** | Pet Account attached to User & Info Management | `Pet` model under `PetOwnerProfile`, owner scoping, non-negative age validation, `simple_format` care notes, card container UI |
| **3a-c** | Post CRUD, multiple pets assignment, custom content | `Post` model under `PetOwnerProfile`, `PostPet` join table, private default visibility, card container UI |
| **4a-c** | Service types, relevant info, searchable services | `CareTask` enums, PostgreSQL full-text search (`pg_search`), service tags |
| **5a-c** | Friends, Comments, Privacy Restrictions | `Friendship`, `Comment`, visibility scopes (`public`, `friends_only`, `private`) |
| **6a-c** | Condensed/searchable views, fast navigation, low latency | Turbo Frames, Turbo Streams, indexed database queries, persistent banner navigation |
| **7a, 7a.i** | Chatbot query for pet tips, edit & publish as post | AI Client service object, Stimulus Chat controller, Tip Post builder |
| **8a-e** | Date ranges, place naming, recurring care tasks, durations, overnights | `Post` date range fields, `place_type`, `CareTask` recurrence & overnight flags |
| **9a-d** | Quoted $\rightarrow$ Agreed $\rightarrow$ Settled price, 100% Simulated Payment | Booking pricing state machine, Mock Payment Sandbox Service |
| **10a-c**| Caretaker task logs with timestamps, owner dashboard, reviews | `TaskExecution` logger, real-time Turbo stream updates, `Review` model |
| **11a-d**| Additional Expansions (shared pets, post images, external pet API, brand theming) | Multi-owner pet assignments, Active Storage, External API Client, CSS themes |

---

## 6. Sprint Roadmap & Work Allocation

```mermaid
flowchart LR
    subgraph S1["Sprint 1: Nov 2 - Nov 6 (COMPLETED)"]
        direction TB
        s1_1["Accounts, Auth & Profiles"]
        s1_2["Pet CRUD & Private Posts"]
        s1_3["Heroku Deployment & Auto-CI"]
    end

    subgraph S2["Sprint 2: Nov 9 - Nov 13"]
        direction TB
        s2_1["Care Request Model Expansions"]
        s2_2["Recurring Tasks & Overnight Flags"]
        s2_3["Nested Task Form (Hotwire)"]
    end

    subgraph S3["Sprint 3: Nov 16 - Nov 20"]
        direction TB
        s3_1["Public Feeds & Profiles"]
        s3_2["End-to-End Single Service"]
        s3_3["Oral Exam Demos"]
    end

    subgraph S4["Sprint 4: Nov 30 - Dec 4"]
        direction TB
        s4_1["Friends & Comments"]
        s4_2["Task Logs & Timestamps"]
        s4_3["Pricing & Settlement"]
    end

    subgraph S5["Sprint 5: Dec 7 - Dec 11"]
        direction TB
        s5_1["AI Chatbot & Pet Tips"]
        s5_2["Search & Filters"]
        s5_3["Presentation & Teardown"]
    end

    S1 --> S2 --> S3 --> S4 --> S5
```

| Sprint | Date Range | Primary Focus | Key Deliverables & Milestones | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Sprint 1** | Nov 2 – Nov 6 | Accounts, Pets & Foundations | User stories backlog, Login/Logout, Remember Me (14d), Pet CRUD, Private Care Post listing, Heroku Deployment with auto-deploy CI pipeline. | **DELIVERED** (25/25 pts, Velocity: 25) |
| **Sprint 2** | Nov 9 – Nov 13 | Care Requests & Tasks | Real multi-day care request, place types, recurring task specifications (`CareTask`), overnight flags, dynamic task form, UI cards/containers, profile edit/deactivation. | In Planning |
| **Sprint 3** | Nov 16 – Nov 20 | Visibility & Booking | Public feeds/profiles, 1 end-to-end answerable service booking flow, Oral Exams. | Scheduled |
| **Sprint 4** | Nov 30 – Dec 4 | Collaboration & Verification | Friends, restricted comments, task completion timestamps, simulated price settlement, overnight care. | Scheduled |
| **Sprint 5** | Dec 7 – Dec 11 | AI, Search & Polish | AI chatbot pet tips, tip-to-post workflow, full search/filtering, teardown prep, final presentation. | Scheduled |

### 6.1. Quality Milestones & Sprint Boundary Deliverables
- **Branch Naming Standard:** All feature branches follow `<type>/<2-3-words>` (e.g. `feat/care-request`, `fix/pet-container`). All branches must be merged and closed before sprint end.
- **Sprint Line/Test Coverage Reports:** At the end of each sprint, archive test coverage reports in `sprint_coverage/sprint_<N>/` documenting line and branch coverage metrics.

---

## 7. GitLab Issues & User Story Workflow

All backlog tracking follows `.gitlab/issue_templates/default.md` with the following enhancements:
1. **User Story Format:** `As a [stakeholder], I want [action/capability], So that [business value/personalization]`.
   * **Abstract the Desire/Reasoning:** Focus on user capability and identity/personalization rather than locking down every single form field in the story description. Reserve exact input specifications for Gherkin acceptance criteria.
   * **Multi-Stakeholder Perspective:** Write stories considering Pet Owners, Service Providers / Businesses (Boarding Facilities), and Platform Developers/Administrators.
   * **Professional Tone:** Keep explanations concise, professional, and accessible to all project stakeholders.
2. **Explicit Story Points:** Fibonacci estimation (1, 2, 3, 5, or 8).
3. **Traceability:** Direct quote and requirement reference from `Project Deliverables-Final.pdf`.
4. **Acceptance Criteria in Gherkin:** Mandatory happy path, sad path, and edge cases. Capybara steps must simulate real link clicks.
5. **Testing Verification:** Explicit Cucumber feature file and RSpec request/model spec paths.
6. **Definition of Done:** Reviewed Merge Request, passing full CI test suite (`rspec`, `cucumber`, `rubocop`), and linked task closure.
7. **Issue Closure in MRs:** In Merge Request descriptions, format every linked issue on its own line (`Closes #<id>`) to trigger automated closing in GitLab.

---

## 8. Potential Pitfalls, Technical Risks & Mitigation Strategies

### 8.1. Risk: Over-Complex Modeling of Recurring Care Tasks
- **Challenge:** The anchor scenario requires tasks (e.g. feeding 2x/day, walk 1x/day for 30m) over a 3-day range. Modeling every single minute or building full Google Calendar recurrences will quickly overwhelm a 6-week project.
- **Mitigation:**
  - Model `CareTask` as a requirement specification on the post (`recurrences_per_day: 2, duration_minutes: 30`).
  - Settle the `CareTask` model schema on Day 1 of Sprint 2 to avoid blocking dependent stories and prevent stubs.
  - When a booking is active, generate simple daily occurrence slots or allow the caretaker to log an arbitrary `TaskExecution` against that task ID. Do not build an over-engineered iCalendar recurrence engine.

### 8.2. Risk: Real Money Compliance Violation
- **Challenge:** Requirement 9d states strictly: *"Teams must not take real money."* Integrating real Stripe/PayPal webhooks carries liability and risk of failing course requirements.
- **Mitigation:**
  - Build a clean internal `SimulatedPaymentGateway` service that records virtual ledger balances and simulates payment success/failure with mock delays and confirmations. Zero real credit cards or external bank APIs.

### 8.3. Risk: AI Response Latency & Hallucinations
- **Challenge:** Live LLM API calls can be slow (causing Deliverable 6c page-load lag) or produce unparseable responses.
- **Mitigation:**
  - Isolate the chatbot to an asynchronous Stimulus controller using streaming or Turbo frame updates so page loads remain sub-second.
  - Provide fallback curated pet tips in the database if the external LLM key is rate-limited or offline.

### 8.4. Risk: Dual Roles Friction (Owner vs Sitter)
- **Challenge:** If pet owners and sitters have separate models and logins, testing and user experience become confusing when a pet owner also wants to sit pets for others.
- **Mitigation:**
  - Maintain a single `Account` record with 1-to-1 optional associations (`has_one :pet_owner_profile`, `has_one :caretaker_profile`).
  - Support full lifecycle for profiles: allow editing sitter profile details (bio, services, area) and deactivating/removing roles when not in use.

### 8.5. Risk: Heroku Teardown & Database Destruction
- **Challenge:** Course deliverables require database destruction at final handoff. Ephemeral seeds must be completely reproducible.
- **Mitigation:**
  - Maintain comprehensive, deterministic `db/seeds.rb` so the entire application (accounts, profiles, pets, sample posts, tasks, bookings) can be booted from scratch in seconds and wiped cleanly on command via `rails db:drop db:create db:seed`.
