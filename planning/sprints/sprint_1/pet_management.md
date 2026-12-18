# Feature: Pet Management & Profiles

> **Status:** COMPLETED & MERGED in Sprint 1  
> **Delivered Stories:** #6, #20  

---

## User Story 1: Add a pet to my owner profile (Issue #6, MR !5)

**As a pet owner,**  
**I want to add a pet under my owner profile with its name, species, breed, age and care notes,**  
**So that I can attach it to care requests.**

**Story Points: 2** · **Owner: Justen** · **Status: Merged in !5**

### Customer need
> "2. Pet Account: a. User should be able to create an account for their pet that's attached to their account." — *Project Deliverables-Final.pdf, Req 2a*

### Acceptance criteria (Cucumber)
- `features/add_pet.feature`:
  1. Owner adds a cat (Happy Path)
  2. Pet without a name (Sad Path - validation error)

### Implementation Details
- `Pet` model belongs to `PetOwnerProfile` (`pet_owner_profile_id`).
- Model validates presence of `name` and `species`, and numericality of `age` (`min: 0`).
- Care notes rendered using `simple_format` to preserve line breaks.
- Scoped to `current_account.pet_owner_profile`. Caretaker-only accounts receive a prompt to create an owner profile.
- Reusable `_form` partial established for creation and editing.

### Tests that prove this story is done
- **Cucumber:** `features/add_pet.feature` (2 scenarios)
- **RSpec:** `spec/models/pet_spec.rb`, `spec/requests/pets_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !5
- [x] Closes #6, #56, #57, #58

---

## User Story 2: Edit or remove a pet (Issue #20, MR !6)

**As a pet owner,**  
**I want to update or remove my pet's info,**  
**So that sitters always see accurate details.**

**Story Points: 2** · **Owner: Justen** · **Status: Merged in !6**

### Customer need
> "2. Pet Account: b. User should be able to manage their pet's info." — *Project Deliverables-Final.pdf, Req 2b*

### Acceptance criteria (Cucumber)
- `features/manage_pet.feature`:
  1. Owner updates care notes (Happy Path)
  2. Owner removes a pet (Happy Path with Turbo 303 redirect)
  3. Another user tries to edit my pet (IDOR protection - "You can only manage your own pets")

### Implementation Details
- Extended `PetsController` with `show`, `edit`, `update`, and `destroy`.
- Security filter `set_own_pet` loads records exclusively through `current_account.pet_owner_profile.pets`.
- Individual pet profile page (`app/views/pets/show.html.erb`) with Edit and Remove buttons.

### Tests that prove this story is done
- **Cucumber:** `features/manage_pet.feature` (3 scenarios)
- **RSpec:** `spec/requests/pets_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !6
- [x] Closes #20, #59, #60, #61
