# Feature: AI Chatbot for Pet Tips & Post Publishing

---

## User Story 1: Query Chatbot for Pet Care Tips

**As a registered pet owner or sitter,**  
**I want to ask an AI chatbot questions about pet care, symptoms, or behavior,**  
**So that I can get immediate advice and actionable tips for pressing pet care issues.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "7. AI Integration: a. Users should be allowed to query a chatbot for pet tips." — *Project Deliverables-Final.pdf, Req 7a*  
> "...and, from users or a chatbot, get tips for pressing issues. Go out there and support our pets (like Mowgli)!" — *One-PageSummary-Final.pdf*

### Acceptance criteria

```gherkin
Feature: AI Pet Tips Chatbot

  Scenario: User queries chatbot for behavioral advice (Happy Path)
    Given I am logged in to Pets-Ward
    When I open the AI Pet Tips assistant
    And I enter "What should I do if my dog gets anxious during thunderstorms?"
    Then the chatbot should stream or return practical care advice
    And the response should suggest calming techniques and bedtime comfort routines

  Scenario: Chatbot service is offline or rate-limited (Sad Path)
    Given the external AI API client is experiencing a network failure
    When I submit a query to the AI assistant
    Then I should receive a graceful fallback message "AI assistant is temporarily unavailable; here are standard community pet care guidelines."
    And the application should remain responsive without crashing
```

### Test that proves this story is done
- **Cucumber:** `features/ai_chatbot.feature`, scenarios: "User queries chatbot for behavioral advice", "Chatbot service is offline or rate-limited"
- **RSpec:** `spec/services/ai_chatbot_service_spec.rb`, `spec/requests/ai_chats_spec.rb`
- **Seams, doubles, fixtures needed:** WebMock / VCR double for external LLM API endpoint; fixture for canned pet advice responses.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Build `AiChatbotService` client wrapping LLM API (Gemini or OpenAI) with system prompt specialized in pet care
- [ ] #TBD: Build interactive chat widget with Stimulus controller
- [ ] #TBD: Implement WebMock stubbing in RSpec to prevent live API calls during CI builds

/label ~"User Story" ~"Sprint 5" ~"AI Integration"

---

## User Story 2: Transform AI Response into a Community Pet Tips Post

**As a pet owner or sitter who received useful AI advice,**  
**I want to edit and publish the chatbot's tip as a community Pet Tips post,**  
**So that other pet lovers in the Pets-Ward community can learn from the advice.**

**Story Points: [1, 2, 3, 5, or 8]**

### Customer need
> "7. AI Integration: a. i. Users should be able to edit and create a pet tips post from the response." — *Project Deliverables-Final.pdf, Req 7a.i*

### Acceptance criteria

```gherkin
Feature: Convert AI Tip into Community Post

  Scenario: User converts AI response into an edited public post (Happy Path)
    Given the chatbot provided an answer on "Calming Dog Anxiety"
    When I click "Create Pet Tips Post from this Advice"
    Then I should be navigated to a new post form with:
      | Post Type   | Pet Tip                                  |
      | Title       | 5 Tips for Calming Dogs in Thunderstorms |
      | Body Content| [Pre-populated with AI response text]    |
    When I edit the title and add a personal note "Works great for Mowgli!"
    And I submit the post as "Public"
    Then the post should be published to the community feed under the "Pet Tips" category
```

### Test that proves this story is done
- **Cucumber:** `features/ai_tip_to_post.feature`
- **RSpec:** `spec/requests/posts_spec.rb`, `spec/models/post_spec.rb`
- **Seams, doubles, fixtures needed:** Fixtures for posts with `post_type: pet_tip`.

### Definition of done
- [ ] All acceptance scenarios pass
- [ ] RSpec examples above pass
- [ ] Task issues linked below are closed
- [ ] Merged to the default branch through a reviewed merge request

### Tasks
- [ ] #TBD: Add "Create Tip Post" action linking AI chat session to `posts#new` with prepopulated params
- [ ] #TBD: Allow user to edit, refine, and tag the post before publishing

/label ~"User Story" ~"Sprint 5" ~"AI Integration"
