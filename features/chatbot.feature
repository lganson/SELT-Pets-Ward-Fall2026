Feature: Pet tips chatbot
  As a user,
  I want to ask a chatbot for pet care tips,
  So that I can get quick help with pressing issues.

  Background:
    Given I am logged in as "mowgli_mom"

  Scenario: User gets a tip
    Given the chatbot will answer "Keep chocolate out of reach"
    When I ask the chatbot "Can cats eat chocolate?"
    Then I should see "Keep chocolate out of reach"
    And I should see "Tips aren't a substitute for a vet"

  Scenario: Chatbot service is unavailable
    Given the chatbot service is down
    When I ask the chatbot "Can cats eat chocolate?"
    Then I should see a saved tip instead
    And I should see "Live tips are unavailable right now"

  Scenario: Empty question
    When I ask the chatbot an empty question
    Then I should see "Ask a question to get a tip"
