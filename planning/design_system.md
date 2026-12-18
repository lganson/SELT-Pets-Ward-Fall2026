# Pets-Ward Frontend Design System & AI-Assisted UI Engineering

This document explains how the Pets-Ward frontend was systematically designed around **Apple's Human Interface Guidelines (HIG)** and implemented through a **structured, guardrail-driven AI agent workflow**. Rather than improvising ad-hoc styles or prompting an AI for one-off pages, the team established an explicit design token architecture, a deterministic CSS cascade, progressive-enhancement Stimulus interactions, and human-reviewed quality gates.

---

## 1. Design Philosophy & Apple HIG Foundations

Pets-Ward is a warm, editorial pet-care hospitality platform built without heavy JavaScript SPA frameworks or utility-class bloat. Every layout and component decision maps back to four core Apple HIG principles:

### Clarity & Editorial Typography
- **Restrained Type Scale (`40 / 28 / 20 / 16 / 14px`)**: Defined in `app/assets/stylesheets/01_tokens.css` and enforced in `02_base.css`. Headings use `Fraunces` (an editorial optical serif with `text-wrap: balance`), paired with `Plus Jakarta Sans` for crisp UI controls and body text, plus monospace / tabular numerals for prices, counts, and calendar dates.
- **WCAG AA Contrast by Construction**: Every foreground ink token (`--label-primary`, `--label-secondary`, `--label-tertiary`) is calibrated for at least **4.5:1** contrast against both the page canvas and raised surfaces in Light and Dark appearances.
- **Spatial Rhythm on an 8px Grid**: All spacing derives from `--space-1` (`8px`) through `--space-8` (`64px`), with `--section-gap: 56px` separating major page sections.

### Deference & Unboxed Content Hierarchy (`AGENTS.md` Rule 5)
- **Photo-First Domain Cards**: Elevated cards are reserved strictly for domain objects—**pets**, **care request posts**, and **care tasks**—using photo-first framing (image on top, scannable metadata below) with light ambient elevation instead of heavy borders.
- **No Nested Cards ("Unboxed" Chrome)**: Page sections, sidebars, forms, KPI stats, comments, and offer lists are never wrapped in nested boxes. They are separated by whitespace, section headings, and 1px hairline dividers (`--hairline`).
- **Consistent Action Affordances**: Page-level navigation and edit actions (e.g., *Back to My Posts*, *Edit post*, *Delete post*) use consistent button classes (`btn`) rather than mixed plain links and buttons.

### Depth, Translucent Materials & Motion
- **Single Raised Surface Model**: Instead of arbitrary gray-on-gray nesting, pages sit on a warm canvas (`--bg-canvas`) with one raised surface (`--bg-surface`) and subtle ambient shadows (`--shadow-raised`, `--shadow-popover`).
- **Liquid Glass Chrome**: Sticky navigation bars, floating badges, popovers, and auth sheets use translucent backgrounds (`--glass-nav-bg`, `--glass-popover-bg`) with `backdrop-filter` and a subtle top specular highlight (`--glass-specular`).
- **Apple Deceleration & Spring Curves**: Transitions use `--ease-apple: cubic-bezier(0.25, 1, 0.5, 1)` and `--ease-spring: cubic-bezier(0.16, 1, 0.3, 1)` across four standardized durations (`150ms`, `260ms`, `300ms`, `500ms`).

### Appearance Modes & Accessibility
- **Explicit Light & Dark Appearances**: Light mode is the default; Dark mode activates via `:root[data-theme="dark"]` (`01_tokens.css`), redefining every semantic color, glass surface, hairline, status pill, and shadow token with a warm dark palette rather than pure `#000000`.
- **Zero-Flash (Anti-FOUC) Theme Boot**: A CSP-safe inline script (`javascript_tag nonce: true` in `app/views/layouts/application.html.erb`) reads `localStorage["petsward-theme"]` before first paint and updates both `document.documentElement.dataset.theme` and `<meta name="theme-color">` (`#FBF8F3` light / `#141311` dark).
- **System Preference Respect**:
  - `@media (prefers-reduced-transparency: reduce)` (`01_tokens.css`) disables `backdrop-filter` and falls back to opaque `--bg-surface` fills.
  - `@media (prefers-reduced-motion: reduce)` (`02_base.css`) collapses animations, transitions, and smooth scrolling.
- **Keyboard & Screen-Reader Semantics**: Native `<dialog>` elements for modals, visible `:focus-visible` focus rings (`2px solid var(--accent-primary)`), ARIA states (`role="switch"`, `aria-expanded`, `aria-current="page"`), and `.sr-only` backing form controls so screen readers, keyboard users, and non-JS tests interact with identical semantics.

---

## 2. Design Token Specification (`app/assets/stylesheets/01_tokens.css`)

All styling layers consume semantic CSS custom properties from `01_tokens.css`. Hardcoded hex values are avoided in component stylesheets so Light and Dark modes remain automatically consistent.

### Color & Surface Tokens

| Semantic Role | Token | Light Mode | Dark Mode | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **Page Canvas** | `--bg-canvas` | `#FBF8F3` | `#141311` | Warm alabaster / warm charcoal backdrop |
| **Raised Surface** | `--bg-surface` | `#FFFFFF` | `#1F1D1A` | Primary card, sheet, and popover surface |
| **Secondary Surface** | `--bg-surface-secondary` | `#F3EFE8` | `#282622` | Subtle grouped pills and inactive tabs |
| **Primary Accent (Pine)** | `--accent-primary` | `#1F6F4A` | `#6AD09D` | Primary actions, active states, links |
| **Warm Accent (Terracotta)** | `--brand-terracotta` | `#C85A32` | `#E87A54` | Caretaker role highlights & badges |
| **Rating / Pending (Honey)** | `--brand-honey` | `#D99626` | `#F2C05E` | Ratings and warm visual accents |
| **Primary Ink** | `--label-primary` | `#1C1B19` | `#F5F2EC` | Headings and primary copy (>= 4.5:1) |
| **Secondary Ink** | `--label-secondary` | `#5C5852` | `#B8B2A8` | Metadata, labels, captions (>= 4.5:1) |
| **Hairline Divider** | `--hairline` | `rgba(28,27,25,0.10)` | `rgba(245,242,236,0.11)` | Unboxed section separators |

### Soft-Fill Status Pills

| Domain State | Background Token | Ink Token | Usage |
| :--- | :--- | :--- | :--- |
| **Open / Pending** | `--status-pending-bg` | `--status-pending-text` | Open care requests & pending offers |
| **Booked / Accepted** | `--status-booked-bg` | `--status-booked-text` | Confirmed bookings & active availability |
| **Settled / Past** | `--status-settled-bg` | `--status-settled-text` | Completed stays & archived items |
| **Declined / Cancelled** | `--status-declined-bg` | `--status-declined-text` | Declined offers, destructive alerts |

### Geometry & Motion Tokens

| Category | Tokens | Values |
| :--- | :--- | :--- |
| **Concentric Radii** | `--radius-photo`, `--radius-control`, `--radius-lg`, `--radius-pill` | `16px`, `12px`, `20px`, `9999px` |
| **Spacing Grid** | `--space-1` .. `--space-8`, `--section-gap` | `8px, 16px, 24px, 32px, 40px, 48px, 64px`, `56px` |
| **Motion Timing** | `--dur-fast`, `--dur-base`, `--dur-photo`, `--dur-reveal` | `150ms`, `260ms`, `300ms`, `500ms` |

---

## 3. Deterministic 9-Layer Modular CSS Architecture

Early feature velocity produced a monolithic `main.css` (> 3,700 lines) where selectors competed unpredictably. During the Sprint 5 redesign, the team retired `main.css` and split the entire stylesheet suite into **9 explicitly ordered Sprockets layers** declared in `app/assets/stylesheets/application.css`:

| Layer | File | Responsibility |
| :--- | :--- | :--- |
| **01** | `01_tokens.css` | Design tokens, Light/Dark palettes, reduced-transparency fallbacks |
| **02** | `02_base.css` | Reset, typography scale, workspace containers, utilities, reduced-motion |
| **03** | `03_nav.css` | Translucent sticky navigation banner, user menu, theme toggle switch |
| **04** | `04_components.css` | Buttons, forms, cards, status pills, modals, photo dropzones, custom date calendar |
| **05** | `05_landing.css` | Public landing hero, live-status pills, feature showcases |
| **06** | `06_browse.css` | Search filter pill, interactive category bar, photo-first browse grid & FLIP states |
| **07** | `07_detail_timeline.css` | Care request detail view, photo hero framing, care-task timelines, offers & comments |
| **08** | `08_hubs_social.css` | Unified `/profile` hub, owner/sitter dashboards, sitter calendar, AI pet-care chatbot |
| **09** | `09_auth.css` | Translucent authentication sheets and sign-in/sign-up layouts |

This layered manifest prevents CSS specificity wars, keeps page-specific rules isolated, and gives both humans and AI agents a single unambiguous home for every new style rule.

---

## 4. Iconography, Media & Progressive-Enhancement Interactions

### Unified Icon & Illustration System
- **Lucide SVG Set (`app/helpers/icon_helper.rb`)**: A curated inline SVG helper renders crisp icons with a uniform **`1.75` stroke weight** and `stroke="currentColor"`, eliminating mixed emoji/raster icons and ensuring automatic Light/Dark mode contrast.
- **Role & Empty-State Illustrations (`app/helpers/profile_icons_helper.rb`)**: Custom inline SVGs inherit `currentColor` and adapt to theme changes; AI-generated role icons are explicitly credited in `CREDITS.md`.
- **Photo-First Fallbacks**: `Post#display_photo` automatically resolves a post's custom upload or falls back to the primary linked pet's ActiveStorage photo (`Pet#photo`), ensuring browse grids remain visually rich even when an owner skips uploading a separate cover photo.

### Zero-SPA Hotwire / Stimulus Interaction Layer (`app/javascript/controllers/`)
Instead of introducing React or a Node bundler, rich client interactions are implemented as small, self-contained Stimulus controllers layered over standard Rails server-rendered HTML and Turbo Frames:

| Controller | Purpose |
| :--- | :--- |
| `theme_controller.js` | Toggles Light/Dark theme, persists `localStorage["petsward-theme"]`, syncs `<meta name="theme-color">` and `aria-checked` |
| `date_picker_controller.js` | Custom Apple-styled range calendar popover triggered by unified single-button date displays over `.sr-only` native `<input type="date">` fields |
| `browse_transition_controller.js` | FLIP grid animations inside Turbo Frame `#browse_results` when switching categories or filters |
| `photo_upload_controller.js` & `avatar_preview_controller.js` | Drag-and-drop photo dropzones with instant client-side `URL.createObjectURL` previews |
| `photo_frame_controller.js` | Detects portrait vs. landscape image aspect ratios to frame hero photos without awkward cropping |
| `services_picker_controller.js` | Interactive pill-based multi-select for caretaker services synced to form fields |
| `modal_controller.js` & `confirm_modal_controller.js` | Accessible native `<dialog>` confirmation and detail sheets |
| `sitter_calendar_controller.js` & `care_task_builder_controller.js` | Interactive availability calendar and structured recurring care-task builder |
| `tabs_controller.js` & `dropdown_controller.js` | Accessible tab panels and header navigation dropdown menus |
| `chatbot_controller.js` | Interactive pet-care assistant with visual recommendation cards and one-click tip drafting |

---

## 5. How We Engineered the UI With AI Agents

AI coding agents were used as force multipliers inside a strict software-engineering harness—never as an unguided UI generator.

### 1. Wireframes, Specs & Guardrails Before Prompting
- **Reference Wireframes First**: Initial owner and sitter dashboard layouts were drafted in `planning/wireframes/dashboard_designs.md` and mapped to sprint user stories in `planning/sprints/`.
- **Codified Agent Rules (`AGENTS.md` & `planning/process.md`)**: Every agent session loaded explicit repository guardrails:
  - **Rule 4 (No Orphan Pages)**: Every Cucumber scenario must click real UI links and buttons (`click_link`, `click_button`), never jump directly via `visit`.
  - **Rule 5 (UI Containers & Card Packaging)**: Enforces photo-first cards for domain objects, prohibits nested cards, and requires consistent button styling.
  - **Rule 6 (Full Suite Always)**: Prohibits declaring work done after running a single spec file; requires full RSpec, Cucumber, and RuboCop passes.
  - **Rule 9 (Mirror UI Constraints in Models)**: Every UI validation (e.g., `min: 0`, avatar MIME/size limits) must be backed by ActiveRecord and database constraints.
  - **Git Safety Guardrails**: Agents never commit directly to `main`, never open or merge MRs autonomously, and follow Conventional Commits.

### 2. Scoped Merge Requests & Human-in-the-Loop Peer Review
Rather than merging one opaque AI-generated overhaul, frontend evolution was broken into focused, peer-reviewed Merge Requests linked to GitLab user stories and child tasks:
- **MR `!69` (`feat/ui-touchup`)**: Early layout consistency, spacing, and view cleanup.
- **MR `!70` (`feat/ui-redesign`)**: Token system (`01_tokens.css`), 9-layer CSS refactor, Light/Dark appearance toggle, profile avatars, and unified `/profile` hub.
- **MR `!71` (`feat/ui-polish`)**: Pet photo attachments, photo-first cards, custom HIG Browse calendar date picker, interactive service picker, FLIP transitions, and visual chatbot cards.

Human code reviews caught and corrected real issues across every round—for example:
- Removing duplicate `<label for="account_avatar">` elements flagged during accessibility review (`!70`).
- Moving ActiveRecord filtering before `.limit(3)` on sitter dashboard cards and adding regression specs (`!70`).
- Updating `<meta name="theme-color">` dynamically in the anti-FOUC boot script so mobile browser chrome matches Dark Mode (`!70`).
- Fixing Windows `ActiveStorage::IntegrityError` binary-mode reads via `config/initializers/active_storage_db_binmode.rb` (`!70`).
- Adding `skip_nil: true` on external Wikipedia visual-card caching and semantic `<article>` markup on shared post cards (`!71`).
- Iteratively refining the Browse search pill's date picker from fragmented native date sub-fields into a single cohesive clickable button backed by an `.sr-only` date input (`!71`).

### 3. Automated Verification Pyramid
Every AI-assisted UI iteration was gated on automated static analysis, unit/request specs, headless browser JavaScript specs, and end-to-end acceptance tests:
- **Lint & Security**: `bundle exec rubocop` (0 offenses across 272 files) and `bundle exec brakeman` (0 application security warnings).
- **RSpec Suite (`759` examples)**: Includes 5 headless Chrome JavaScript system specs in `spec/system/` verifying real DOM & browser behavior:
  - `theme_toggle_js_spec.rb` (Light/Dark persistence across reloads + `theme-color` sync)
  - `browse_date_picker_js_spec.rb` (custom HIG calendar popover open/select/clear/filter round-trip)
  - `navigation_dropdown_js_spec.rb` (header dropdown open/close & keyboard behavior)
  - `post_care_tasks_js_spec.rb` (dynamic care task builder & browser navigation)
  - `chatbot_js_spec.rb` (pet-care assistant interactions)
- **Cucumber BDD Suite (`168` scenarios, `890` steps)**: Verifies complete multi-role user journeys through clicked UI controls, achieving **~95.5% merged line coverage** and **~84.1% branch coverage**.

### 4. Transparent Asset & Tool Attribution
All AI-generated visual assets are documented in [`CREDITS.md`](../CREDITS.md), and our team's AI tool usage and workflow conventions are recorded in the GitLab project wiki (`ai-tools`).
