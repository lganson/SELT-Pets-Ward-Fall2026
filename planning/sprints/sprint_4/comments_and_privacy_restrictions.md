# Feature: Comments & Privacy Restrictions

---

## User Story 1: Restricted Comments & Post Visibility

**As a pet owner posting a care request,**  
**I want to restrict my post and its comments to friends only,**  
**So that my sensitive home location and routine details are kept private from strangers.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "5. Post Collaboration: b. Posts should be able to have comments. c. Posts and comments should be able to be restricted." — *Project Deliverables-Final.pdf, Req 5b, 5c*

### Acceptance criteria

```gherkin
Feature: Post Comments and Privacy Restrictions

  Scenario: Friend comments on a friends-only care post (Happy Path)
    Given Alice has a care post marked as "Friends Only"
    And Bob is confirmed friends with Alice
    When Bob visits Alice's post
    And Bob submits a comment "Happy to watch Mowgli if needed!"
    Then the comment should appear under Alice's post
    And Alice should see Bob's comment

  Scenario: Non-friend attempts to view and comment on friends-only post (Sad Path)
    Given Alice has a care post marked as "Friends Only"
    And Charlie is NOT friends with Alice
    When Charlie tries to access Alice's post URL
    Then Charlie should see "Access restricted to friends only"
    And Charlie cannot view the post or post comments
```

### Test that proves this story is done
- **Cucumber:** `features/comments_restrictions.feature`, scenarios: "Friend comments on a friends-only care post", "Non-friend attempts to view and comment on friends-only post"
- **RSpec:** `spec/models/comment_spec.rb`, `spec/policies/post_policy_spec.rb`, `spec/policies/comment_policy_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for users, friendships, and posts with `visibility: friends_only`.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create Comments migration with `post_id`, `account_id`, `body`, and timestamps
- [ ] #TBD: Implement Pundit authorization policies enforcing `friends_only` check via `author.friends_with?(current_user)`
- [ ] #TBD: Build Hotwire Turbo stream comment form for instant discussion updates

/label ~"User Story" ~"Sprint 4" ~"Social"
