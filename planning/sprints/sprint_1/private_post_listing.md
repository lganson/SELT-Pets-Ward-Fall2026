# Feature: Private Post Creation & Management

> **Status:** COMPLETED & MERGED in Sprint 1  
> **Delivered Story:** #17 (Draft private post)  
> **Follow-Up (Sprint 2):** Post editing, deletion, and public sharing  

---

## User Story 1: Draft private post (Issue #17, MR !11)

**As a pet owner,**  
**I want to draft a private care request post tagged to one or more of my pets,**  
**So that I can see it under My Posts without exposing it to the public before it's ready.**

**Story Points: 3** · **Owner: Chris** · **Status: Merged in !11**

### Customer need
> "Sprint 1 (Nov 2 to Nov 6) — User stories, accounts, login and logout, pets, and a post listed privately." — *One-PageSummary-Final.pdf*  
> "3. Post Creation: a. User should be able to create, edit, and delete posts. c. User should be able to customize post content." — *Project Deliverables-Final.pdf, Req 3a, 3c*

### Acceptance criteria (Cucumber)
- `features/private_post.feature`:
  1. Owner drafts a post for two pets (Happy Path)
  2. Post with no pets (Sad Path - validation requires at least one pet)
  3. Another user opens my private post (Authorization boundary - sees "Post not found" 404)

### Implementation Details
- `Post` model belongs to `PetOwnerProfile` (`pet_owner_profile_id`).
- Default visibility is `private`.
- `PostPet` join table (`post_pets`) associates a post with one or more owned pets.
- Validates that tagged pets belong exclusively to the author's owner profile.
- `PostsController` actions: `index`, `new`, `create`, `show`.
- Non-owners receive a clean "Post not found" message to prevent information disclosure.
- Links added to banner in navigation follow-up (!13).

### Tests that prove this story is done
- **Cucumber:** `features/private_post.feature` (3 scenarios)
- **RSpec:** `spec/models/post_spec.rb`, `spec/requests/posts_spec.rb`

### Definition of done
- [x] All acceptance scenarios pass
- [x] RSpec examples pass
- [x] Merged to main through MR !11
- [x] Closes #17, #77, #78, #79
