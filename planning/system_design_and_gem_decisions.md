# Pets-Ward: System Design Decisions & Gem Selection Record

This document records the core architectural decisions, gem selections, and technical trade-offs across all 5 sprints for the **Pets-Ward** pet sitting platform, as referenced in `Planning/project_planning.md` and the sprint user stories.

---

## 1. Authentication & Session Duration (Sprint 1)

### Context & Deliverable Requirements
- **Deliverable 1a, 1b, 1c, 1d:** Secure user account creation, login/logout, session retention across visits with configurable expiration (e.g., 14-day persistent cookies), and identifiable info privacy tiers.
- **Requirement:** Support users acting as Pet Owners, Pet Sitters, or both seamlessly.

### Gem Options
| Option | Details | Pros | Cons |
| :--- | :--- | :--- | :--- |
| **Option A (Recommended): Native Rails Auth (`has_secure_password` + `bcrypt`)** | Uses Rails standard `has_secure_password`, custom `SessionsController`, and signed HTTP-only cookies with `expires: 14.days.from_now`. | Lightweight, zero magic, maximum flexibility for custom dual profiles, zero gem bloat, easy to test and debug for course evaluation. | Requires implementing ~40 lines of standard controller session logic. |
| **Option B: `devise` Gem** | Heavyweight authentication engine with generators for database authenticatable, rememberable, etc. | Turnkey login forms and standard modules. | High overhead, complex overrides for custom profile initialization and Turbo Streams, opinionated routing that conflicts with custom multi-role flows. |

### Proposed Decision
- **Adopt Option A (Native Rails Auth via `bcrypt`):** Implement a clean, modern Rails 7.2 authentication flow with `has_secure_password` and a `SessionsController`. Remember-me tokens stored in signed HTTP-only cookies.

---

## 2. Authorization & Privacy Restrictions (Sprint 1 & Sprint 4)

### Context & Deliverable Requirements
- **Deliverable 1a, 3a, 5c:** Private posts only viewable by author; friends-only posts and comments restricted to confirmed friends; role-based dashboard actions.

### Gem Options
| Option | Details | Pros | Cons |
| :--- | :--- | :--- | :--- |
| **Option A (Recommended): `pundit` Gem** | Plain Old Ruby Object (PORO) policy classes (`PostPolicy`, `CommentPolicy`, `BookingPolicy`). | Highly explicit, decoupled from controllers, directly testable with RSpec, ideal for granular rules (e.g. `friends_only?`, `owner?`). | Requires adding `gem "pundit"`. |
| **Option B: `cancancan` Gem** | Centralized `Ability` definition file with rule matchers. | Single file configuration. | Can become a monolithic bottleneck as rules grow complex; less clean with Turbo Frames. |
| **Option C: Ad-hoc Controller Filters** | `before_action` checks inside each controller. | No extra gem. | Violates DRY, hard to audit for security grading, high risk of authorization bypass bugs. |

### Proposed Decision
- **Adopt Option A (`pundit`):** Provides clean, auditable policy objects matching course security expectations and cucumber acceptance criteria.

---

## 3. Testing Stack & Acceptance Testing (Sprint 1 – 5)

### Context & Deliverable Requirements
- Every sprint user story explicitly requires Cucumber Gherkin feature files (`features/*.feature`) and RSpec model/request specs (`spec/*/*_spec.rb`), plus mock seams.
- The base Rails app currently only has standard Minitest (`test/`).

### Gem Options
| Option | Details | Pros | Cons |
| :--- | :--- | :--- | :--- |
| **Option A (Recommended): Add RSpec & Cucumber Suite** (`rspec-rails`, `cucumber-rails`, `factory_bot_rails`, `database_cleaner-active_record`, `webmock`) | Standard BDD stack matching all user stories verbatim. | Exact 1:1 parity with the Gherkin acceptance criteria in all sprint stories; clear fixtures via FactoryBot; HTTP mocking via WebMock. | Requires setting up `spec/` and `features/` directories in Gemfile. |
| **Option B: Standard Minitest + Capybara Only** | Stick with default `test/` folder and rewrite all story test definitions to Minitest. | No extra gems needed. | Deviates from the existing user story specifications and course documentation. |

### Proposed Decision
- **Adopt Option A:** Configure `rspec-rails`, `cucumber-rails`, `factory_bot_rails`, and `webmock` in `:development, :test` groups.

---

## 4. Frontend CSS & UI Framework (Sprint 1 – 5)

### Context & Deliverable Requirements
- **Deliverable 6a-c & 11d:** Condensed and searchable filterable views, fast mobile/desktop navigation with sub-second delay, responsive cards, and on-brand template theming.

### Gem Options
| Option | Details | Pros | Cons |
| :--- | :--- | :--- | :--- |
| **Option A (Recommended): Bootstrap 5 via Importmaps / Sprockets** (`bootstrap` gem or CDN/importmap) | Standard responsive grid, cards, badges (status badges for tasks/bookings), modals, alerts. | Ultra-fast prototyping, accessible, reliable across browsers, zero complex node/npm build step needed. | Class-heavy markup. |
| **Option B: Tailwind CSS (`tailwindcss-rails`)** | Modern utility-first CSS framework. | High styling flexibility and custom brand palettes. | Requires standalone Tailwind executable watcher and asset build pipeline in CI/Heroku. |

### Proposed Decision
- **Adopt Option A (Bootstrap 5):** Maximizes velocity and reliability for a 3-developer team on a 6-week schedule, working harmoniously with Rails 7.2 Hotwire/Turbo.

---

## 5. Search & Filtering Architecture (Sprint 3 & Sprint 5)

### Context & Deliverable Requirements
- **Deliverable 4c & 6a:** Posts and pet services must be searchable and filterable by service type (walking, feeding, overnight), place, date range, and price with sub-500ms response time.

### Gem Options
| Option | Details | Pros | Cons |
| :--- | :--- | :--- | :--- |
| **Option A (Recommended): Scoped ActiveRecord Queries + PostgreSQL Indexes + Turbo Frames** | Composable ActiveRecord scopes (`.by_service`, `.by_date_range`, `.by_location`, `.by_price`) with PostgreSQL GIN/B-tree indexes. | Zero external gem dependencies, sub-50ms execution speed, 100% testable, updates smoothly via Turbo Frames. | Requires writing clean query objects/scopes. |
| **Option B: `pg_search` Gem** | PostgreSQL native full-text search engine gem. | Good text matching across descriptions. | Overkill for structured relational filters (dates, services, rates). |
| **Option C: `ransack` Gem** | Search form generator DSL. | Quick form generation. | Complex query DSL, harder to integrate cleanly with Hotwire Turbo Frames. |

### Proposed Decision
- **Adopt Option A (ActiveRecord Scopes + Turbo Frames):** Clean, fast, native PostgreSQL querying without brittle gem dependencies.

---

## 6. AI Chatbot Provider & Architecture (Sprint 5)

### Context & Deliverable Requirements
- **Deliverable 7a, 7a.i:** Users query a chatbot for pet care tips (e.g. thunderstorm anxiety, puppy diets) and can edit/publish the advice as a "Pet Tips" post. Must handle rate limits or offline scenarios gracefully without crashing.

### Gem Options & Architectural Choices
| Option | Details | Pros | Cons |
| :--- | :--- | :--- | :--- |
| **Option A (Recommended): Direct Faraday HTTP Client for Google Gemini API + Local Canned Fallback** | `AiChatbotService` calling Gemini REST API via `Faraday` with an offline fallback library of structured pet tips. | Fast, generous free token tier, no heavy external SDK locks, guaranteed to pass testing even if offline/keys are missing. | Need to write HTTP request helper (~30 lines). |
| **Option B: `ruby-openai` Gem (OpenAI ChatGPT)** | Uses OpenAI API via community gem. | Popular standard. | Requires paid API credit key; external gem dependency. |
| **Option C: Pure Mock Service Only** | Internal mock responses only. | Zero external setup. | Does not demonstrate real external AI integration for final presentation. |

### Proposed Decision
- **Adopt Option A (Gemini API via Faraday + Canned Fallback):** Real AI integration when API key is present; seamless local fallback when offline.

---

## 7. Simulated Payment Sandbox Architecture (Sprint 4)

### Context & Deliverable Requirements
- **Deliverable 9a-d, 9d.i:** 3-stage price lifecycle (Quoted $\rightarrow$ Agreed $\rightarrow$ Settled). **Strict Rule:** "Payment must use a simulated or sandboxed path. Teams must not take real money."

### Architectural Choice
| Choice | Details | Rationale |
| :--- | :--- | :--- |
| **Internal Database Ledger (`SimulatedPaymentGateway`)** | Internal service managing `PaymentTransaction` records with simulated reference codes (`SIM-PAY-XXXX`), audit timestamps, and virtual wallet balances. | Completely risk-free; 100% compliant with course rules; no third-party sandbox accounts to expire or fail during oral exams. |

### Proposed Decision
- **Adopt Internal Simulated Payment Ledger:** Fully models financial state transitions without touching external banking rails.

---

## 8. Role Modeling & User Architecture (Sprint 1)

### Context & Deliverable Requirements
- Users need to act as Pet Owners, Pet Sitters, or both (Deliverable 1a, 2a).

### Architectural Options
| Option | Details | Pros | Cons |
| :--- | :--- | :--- | :--- |
| **Option A (Recommended): Unified `Account` (formerly `User`) with Composable 1-to-1 Profiles (`PetOwnerProfile`, `CaretakerProfile`)** | Single login identity; `account.pet_owner_profile` and `account.caretaker_profile` are optional associations created on demand. | Clean separation of concerns, no duplicate accounts, natural toggle between "Owner Mode" and "Caretaker Mode". | Requires 3 related tables (`accounts`, `pet_owner_profiles`, `caretaker_profiles`). |
| **Option B: Single Denormalized `User` Table with Flags** | All fields (`sitter_bio`, `hourly_rate`, `owner_address`) lumped into `users` table. | Single table. | Cluttered schema with many nullable columns; poor domain modeling. |

### Proposed Decision
- **Adopt Option A:** Clean composable profiles supporting seamless dual roles.

---

## 9. External Pet API Integration (Sprint 5)

### Context & Deliverable Requirements
- **Deliverable 11c:** External API for users to search for live pet events, pet adoption, or pet items.

### API Choices
| Choice | Details | Pros |
| :--- | :--- | :--- |
| **Option A (Recommended): Petfinder API / TheDogAPI / TheCatAPI** | REST API providing adoptable pets or rich breed facts, temperament info, and images. | High availability, directly pet-centric, generous free tiers, easy JSON responses. |
| **Option B: Eventbrite / Ticketmaster API** | General event APIs. | Pet events are sparse and sporadic, making live demonstrations unreliable. |

### Proposed Decision
- **Adopt Option A (Petfinder / TheDogAPI / TheCatAPI):** Consistent, reliable, and deeply relevant to the pet-loving audience.

---

## Status of Decisions: CONFIRMED & ADOPTED

All proposed architectural decisions and gem selections below have been reviewed and approved:
- **Authentication:** Native Rails `has_secure_password` + `bcrypt` (Status: **ADOPTED**)
- **Authorization:** `pundit` gem (Status: **ADOPTED**)
- **Testing Suite:** `rspec-rails` + `cucumber-rails` + `factory_bot_rails` + `webmock` (Status: **ADOPTED**)
- **Frontend / CSS:** Bootstrap 5 via importmap/sprockets (Status: **ADOPTED**)
- **Search Engine:** Scoped PostgreSQL ActiveRecord queries + Turbo Frames (Status: **ADOPTED**)
- **AI Chatbot:** Google Gemini API via Faraday with offline curated fallback (Status: **TBD**)
- **Simulated Payment:** Internal virtual ledger service (zero external payment gems) (Status: **ADOPTED**)
- **User Roles:** Unified `Account` (aliased to `User`) with optional `has_one :pet_owner_profile` and `has_one :caretaker_profile` (Status: **ADOPTED**)
- **External API:** Petfinder / TheDogAPI / TheCatAPI for adoption and breed data (Status: **ADOPTED**)
