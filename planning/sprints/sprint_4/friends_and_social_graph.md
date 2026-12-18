# Feature: Friends, Recommendations & Social Graph

---

## User Story 1: Friend Connections Between Pet Owners

**As a pet owner,**  
**I want to connect with other pet owners as friends,**  
**So that I can view their care posts, see recommendations, and share trusted sitters.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "Sprint 4 (Nov 30 to Dec 4) — Friends, comments or messaging, restriction, cost, overnights, completion." — *One-PageSummary-Final.pdf*  
> "5. Post Collaboration: a. Users should be able to friend each other." — *Project Deliverables-Final.pdf, Req 5a*

### Acceptance criteria

```gherkin
Feature: Friend Connections

  Scenario: Sending and accepting a friend request (Happy Path)
    Given I am logged in as "owner1@example.com"
    And user "owner2@example.com" exists
    When I visit owner2's profile and click "Send Friend Request"
    Then owner2 should receive a friend request notification
    When owner2 logs in and clicks "Accept Friend Request"
    Then owner1 and owner2 should be listed as friends on each other's friend lists

  Scenario: Cannot friend oneself (Sad Path)
    Given I am logged in as "owner1@example.com"
    When I view my own profile
    Then the "Add Friend" button should not be displayed
```

### Test that proves this story is done
- **Cucumber:** `features/friendships.feature`, scenarios: "Sending and accepting a friend request", "Cannot friend oneself"
- **RSpec:** `spec/models/friendship_spec.rb`, `spec/requests/friendships_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for users with `Friendship` records in `pending` and `accepted` states.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create friendships table with `account_id`, `friend_id` (referencing `accounts`), `status` (`pending`, `accepted`, `declined`) and unique index
- [ ] #TBD: Build FriendshipsController with create, update (accept), destroy actions
- [ ] #TBD: Add Friends tab to user profiles

/label ~"User Story" ~"Sprint 4" ~"Social"

---

## User Story 2: Sitter Recommendations Among Friends

**As a pet owner,**  
**I want to recommend a pet sitter I had a good experience with on my friend's care post,**  
**So that my friend can book a vetted caretaker they can trust.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "Other pet owners should be shown posts of their friends so that they can recommend pet sitters they've had good experiences with in the past. Anytime a pet owner recommends a pet sitter they've had a good experience with they should get the related post in their feed and a notification." — *project_planning.md*

### Acceptance criteria

```gherkin
Feature: Sitter Recommendations

  Scenario: Recommending a sitter to a friend's post (Happy Path)
    Given user "Alice" is friends with "Bob"
    And Bob has an open care request for his cat
    When Alice views Bob's post and recommends sitter "Taylor"
    Then the post should display "Alice recommended Taylor for this care request"
    And Taylor and Bob should receive in-app notifications
```

### Test that proves this story is done
- **Cucumber:** `features/recommendations.feature`
- **RSpec:** `spec/models/recommendation_spec.rb`, `spec/requests/recommendations_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for friendships and recommendation records.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Create recommendations model linking recommender, post, and recommended sitter
- [ ] #TBD: Build UI modal to tag/recommend a sitter on friends' posts

/label ~"User Story" ~"Sprint 4" ~"Social"
