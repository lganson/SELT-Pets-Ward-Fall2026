Feature: Pet tip posts from the chatbot
  As a user,
  I want to turn a chatbot answer into a pet tip post I can edit,
  So that I can share useful advice with other users.

  Background:
    Given I am logged in as "mowgli_mom"
    And the chatbot answered "Keep chocolate out of reach" to "Can cats eat chocolate?"

  Scenario: User creates a tip post from an answer
    When I make it a pet tip post
    Then I should see a new pet tip post form with the title "Can cats eat chocolate?"
    And the body should contain "Keep chocolate out of reach"

  Scenario: User edits the tip before posting
    Given I started a pet tip post from the answer
    When I change the body to "Keep chocolate and coffee out of reach"
    And I publish the post
    Then I should see "Keep chocolate and coffee out of reach" on the pet tip post
    And it should be labeled "Pet tip"

  Scenario: Tip post with an empty body
    Given I started a pet tip post from the answer
    When I clear the body and publish
    Then I should see "Body can't be blank"

  Scenario: Other users see the tip on Pet Tips
    Given "sam_sits" posted the pet tip "Brush your dog every week"
    When I open Pet Tips
    Then I should see "Brush your dog every week"
    And I should see "sam_sits"
