# UI Design & Dashboard Wireframe References

This document captures wireframes and layout drafts created by the team for the **Pet Owner Dashboard** and **Pet Sitter Dashboard**. These serve as architectural and UI reference designs for upcoming sprint features.

---

## 1. Global Navigation Bar Pattern (Sprint 3 Reference)

Both wireframes share the top navigation bar hierarchy:
- **Brand Identity**: `Pets-Ward` linking to root.
- **Primary Section Links**:
  - Logged-in state: `Browse`, `My Pets`, `My Posts`, `My Offers`, `My Bookings`.
  - Logged-out state: `Log in`, `Sign up`.
- **User Dropdown / Controls**:
  - `Profile` (or `My Profile`), `My Account`, and `Log out` (via HTTP DELETE).

> **Current Implementation**: Governed by **Sprint 3 Issue #32: Navigate quickly**.

---

## 2. Pet Owner / Unified Account Dashboard (Sprint 5 Reference)

![Pet Owner Dashboard Draft](owner_home_dashboard.jpg)

### Overview
A unified dashboard greeting the signed-in user with high-level summary counters and direct access to manage their pets, posts, profile roles, and privacy settings.

### Key Components & Layout
1. **Header & Summary Badges**:
   - Personalized greeting: `"Welcome back, [username]"` with current date.
   - Quick status badges / pills with drill-down links:
     - `My Posts` (e.g., `1 Private Draft >`)
     - `My Pets` (e.g., `2 Pets >`)
     - `My Profile` (e.g., `Owner >`)
2. **Left Column (Primary Content)**:
   - **Recent Posts Card**: Table showing recent care requests (`Title`, `Pets`, `Dates`, `Visibility`), with `View all` link and `+ New Post` button.
   - **Your Pets Card**: Structured visual card container (`card` border, padding) displaying pets with photos, name, age, and breed, plus `Manage` and `+ Add Pet` button actions (per AGENTS.md Rule 5).
3. **Right Column (Sidebar Widgets)**:
   - **Profiles Role Card**: Checklist displaying active profile roles:
     - `Owner Profile` (Status: Bio added, N pets, `Edit` button)
     - `Sitter Profile` (Status: Not set up yet, `Set up Sitter Profile` button)
   - **Privacy Widget**: Quick glance at privacy visibility with `Edit` action:
     - Email (`Private` / `Public` / `Friends Only`)
     - Phone (`Private` / `Public` / `Friends Only`)
     - Address (`Private` / `Public` / `Friends Only`)

### Target Roadmap Placement
- **Sprint 5**: Aligning with **Condensed Views & Low-Latency Navigation** (`planning/sprints/sprint_5/condensed_views_and_navigation.md`, Req 6a).

---

## 3. Pet Sitter Dashboard & Invoicing (Sprint 4 Reference)

![Pet Sitter Dashboard Draft](sitter_home_dashboard.jpg)

### Overview
A dedicated operational portal for caretakers/sitters to monitor upcoming commitments, review completed service history, and track simulated invoice payments.

### Key Components & Layout
1. **Header & Portal Sub-Nav**:
   - Greeting: `"Welcome back [user]"` with current date.
   - Profile quick links: `[View Profile]` and `[Edit Sitter profile]` buttons.
   - Section tabs: `Overview`, `Upcoming (N)`, `Past (N)`, `Payments`.
2. **Left Column (Operations & Schedule)**:
   - **Upcoming Sittings Card**: Boxed container displaying confirmed future bookings with calendar badges (Month/Day), care type, dates, price, and status (`Booked`).
   - **Past Sittings Table**: History log listing dates, pet names, owner contact, and service type (e.g. `Nov 7-9th | Pepper | Dena L. | Walk`).
3. **Right Column (Settlement & Invoicing)**:
   - **Invoicing Widget**: Tracking payments received / settled for completed bookings (e.g., `Pepper | Paid Nov 8 | $60`, `Luna, Misu | Paid Nov 9 | $80`).

### Target Roadmap Placement & Prerequisites
- **Sprint 4**: Requires **Cost Negotiation & Simulated Payment Settlement** (`planning/sprints/sprint_4/cost_and_simulated_settlement.md`, Req 9a–d) and **End-to-End Booking** (`planning/sprints/sprint_3/end_to_end_booking.md` / Sprint 4).
- *Strict Rule*: Do not create temporary stub models or controllers for this view before the `Booking` and `PaymentTransaction` models are implemented.
