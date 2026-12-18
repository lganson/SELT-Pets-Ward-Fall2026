# Feature: User Accounts, Authentication & Profiles

> **Status:** COMPLETED & MERGED in Sprint 1  
> **Delivered Stories:** #5, #12, #14, #15, #13, #16  

---

## User Story 1: Sign up for an account (Issue #5, MR !2)

**As a new pet owner or pet caretaker,**  
**I want to create one account and choose whether I'm an owner, a caretaker, or both,**  
**So that I can use the parts of the site that fit how I'll use it.**

**Story Points: 2** · **Owner: Liam** · **Status: Merged in !2**

### Customer need
> "1. User Account: a. User should be able to create and manage only their account. d. User should have identifiable information of varying security." — *Project Deliverables-Final.pdf, Req 1a, 1d*

### Acceptance criteria (Cucumber)
- `features/sign_up.feature`:
  1. Sign up as a pet owner (Happy Path)
  2. Sign up as both owner and caretaker (Happy Path)
  3. No role chosen (Sad Path)
  4. Email already in use (Sad Path)
  5. Password confirmation does not match (Sad Path)

### Tests that prove this story is done
- **Cucumber:** `features/sign_up.feature` (5 scenarios, 23 steps)
- **RSpec:** `spec/models/account_spec.rb`, `spec/requests/accounts_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !2

---

## User Story 2: Log in and log out (Issue #12, MR !3)

**As a registered user,**  
**I want to log in and log out,**  
**So that only I can act as myself on the site.**

**Story Points: 2** · **Owner: Liam** · **Status: Merged in !3**

### Customer need
> "1. User Account: b. User should be able to log in and log out." — *Project Deliverables-Final.pdf, Req 1b*

### Acceptance criteria (Cucumber)
- `features/login.feature`:
  1. User logs in and then logs out (Happy Path)
  2. Log in with a wrong password (Sad Path)

### Tests that prove this story is done
- **Cucumber:** `features/login.feature` (2 scenarios)
- **RSpec:** `spec/requests/sessions_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !3

---

## User Story 3: Session duration ("Remember me") (Issue #14, MR !8)

**As a returning user,**  
**I want to stay logged in for a set time when I choose "Remember me,"**  
**So that I don't have to log in on every visit, while a shared device doesn't stay logged in forever.**

**Story Points: 2** · **Owner: Justen** · **Status: Merged in !8**

### Customer need
> "1. User Account: c. User should remain logged in for a time." — *Project Deliverables-Final.pdf, Req 1c*

### Acceptance criteria (Cucumber)
- `features/remember_me.feature`:
  1. Remembered user returns a week later (Happy Path)
  2. User who didn't choose Remember me (Browser close logs out)
  3. Remembered session expires after 14 days (Sad Path)

### Tests that prove this story is done
- **Cucumber:** `features/remember_me.feature` (3 scenarios)
- **RSpec:** `spec/models/account_spec.rb`, `spec/requests/sessions_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !8

---

## User Story 4: Manage only my own account (Issue #15, MR !10)

**As a registered user,**  
**I want to edit my account details and password while requiring my current password,**  
**So that my account remains accurate and protected against unauthorized tampering.**

**Story Points: 3** · **Owner: Liam** · **Status: Merged in !10**

### Customer need
> "1. User Account: a. User should be able to create and manage only their account." — *Project Deliverables-Final.pdf, Req 1a*

### Acceptance criteria (Cucumber)
- `features/edit_profile.feature`:
  1. Updating contact details with current password
  2. Updating password with confirmation
  3. Missing current password
  4. Incorrect current password
  5. Password confirmation mismatch
  6. Authorization boundary: user attempting to edit another account (IDOR)

### Tests that prove this story is done
- **Cucumber:** `features/edit_profile.feature` (6 scenarios)
- **RSpec:** `spec/models/account_spec.rb`, `spec/requests/accounts_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !10

---

## User Story 5: Set up owner or sitter profile (Issue #13, MR !9)

**As a new user,**  
**I want to set up an owner profile, a sitter profile, or both,**  
**So that I can request care for my pets, offer care to other people's pets, or do both.**

**Story Points: 3** · **Owner: Chris** · **Status: Merged in !9**

### Customer need
> "1. User Account: a. User should be able to create and manage only their account." — *Project Deliverables-Final.pdf, Req 1a*

### Acceptance criteria (Cucumber)
- `features/profiles.feature`:
  1. New user sets up an owner profile
  2. User adds a sitter profile to an owner account (bio, services, area)
  3. User without an owner profile tries to post a request

### Tests that prove this story is done
- **Cucumber:** `features/profiles.feature` (3 scenarios)
- **RSpec:** `spec/models/pet_owner_profile_spec.rb`, `spec/models/caretaker_profile_spec.rb`, `spec/requests/profiles_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !9

---

## User Story 6: Control who sees my personal details (Issue #16, MR !12)

**As a user,**  
**I want to set each personal detail (phone, address, email) to public, friends only or private,**  
**So that sensitive information stays safe.**

**Story Points: 3** · **Owner: Chris** · **Status: Merged in !12**

### Customer need
> "1. User Account: d. User should have identifiable information of varying security." — *Project Deliverables-Final.pdf, Req 1d*

### Acceptance criteria (Cucumber)
- `features/privacy.feature`:
  1. User makes their phone number public
  2. Private address stays hidden from other users
  3. New details default to private

### Tests that prove this story is done
- **Cucumber:** `features/privacy.feature` (3 scenarios)
- **RSpec:** `spec/models/account_spec.rb`, `spec/requests/public_profiles_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !12
