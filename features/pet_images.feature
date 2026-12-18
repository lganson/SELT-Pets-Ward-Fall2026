Feature: Pet image search

  Background:
    Given "mowgli_mom" owns a "Siamese" cat named "Mowgli"
    And I am logged in as "mowgli_mom"

  Scenario: User searches a breed
    Given the pet API returns 3 images for "Siamese"
    When I search pet images for "Siamese"
    Then I should see 3 images
    And I should see "Images from Pixabay"

  Scenario: Pet API is unavailable
    Given the pet API is down
    When I search pet images for "Siamese"
    Then I should see saved sample images
    And I should see "Live images are unavailable right now"

  Scenario: Breed not found
    Given the pet API returns no images for "Dragon"
    When I search pet images for "Dragon"
    Then I should see "No images found for Dragon"

  Scenario: User attaches a breed image to a pet tip
    Given the pet API returns 3 images for "Siamese"
    And the chatbot will answer "Keep Siamese cats indoors at night"
    When I start a pet tip from the chatbot about "Can Siamese cats go outside?"
    And I select the first pet image and publish the tip
    Then I should see "Pet tip published"
    And I should see the selected pet image on the tip page
