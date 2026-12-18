# Issue #50: an owner adds a photo to a post so sitters can see the pet.
# Attaching a file in a scenario uses Capybara's attach_file:
# https://rubydoc.info/github/teamcapybara/capybara/master/Capybara/Node/Actions#attach_file-instance_method
Feature: Add an image to a post

  Background:
    Given I am logged in as "mowgli_mom"
    And I have a post "Weekend care"
    And I am editing "Weekend care"

  Scenario: Owner adds a photo
    When I attach the photo "mowgli.jpg"
    And I save the post
    Then I should see the photo "mowgli.jpg" on the post

  Scenario: Wrong file type
    When I attach the photo "notes.txt"
    And I save the post
    Then I should see "Image must be a JPG, PNG or WebP"

  Scenario: Image too large
    When I attach a 12 MB photo
    And I save the post
    Then I should see "Image must be under 5 MB"
