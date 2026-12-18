# frozen_string_literal: true

# Step definitions for shared pet profiles (issue #49).
# Reuses "{string} owns a pet named {string}", "I change her care notes to {string}"
# and "I should see {string} on her page" from pet_steps.rb, account_named from
# make_offer_steps.rb and switch_to from friends_steps.rb.

# Opens My Pets from the banner's Owner Hub menu, like a real user would.
# within scopes the click to one part of the page:
# https://rubydoc.info/github/teamcapybara/capybara/master/Capybara/Session#within-instance_method
def open_my_pets
  within(".app-banner") { click_link "My Pets" }
end

When("I share {string} with {string}") do |pet_name, collaborator_name|
  collaborator = account_named(collaborator_name)
  open_my_pets
  click_link pet_name
  fill_in "Share with", with: collaborator.email
  click_button "Share pet"
end

# The collaborator logs in and accepts the pending share from their My Pets page.
When("{string} accepts") do |collaborator_name|
  switch_to(account_named(collaborator_name))
  open_my_pets
  within(".pending-shares") { click_button "Accept" }
end

# Finds the pet's card by its text, then checks for the badge inside it:
# https://rubydoc.info/github/teamcapybara/capybara/master/Capybara/Node/Matchers#has_css%3F-instance_method
Then("{string} should appear on their My Pets page as {string}") do |pet_name, label|
  open_my_pets
  within(".profile-card", text: pet_name) do
    expect(page).to have_css(".badge", text: label)
  end
end

# Sets up an already accepted share directly, since accepting is covered above.
# FactoryBot traits: https://thoughtbot.github.io/factory_bot/traits/summary.html
Given("{string} is shared with {string}") do |pet_name, collaborator_name|
  expect(@pet.name).to eq(pet_name)
  create(:pet_collaboration, :accepted, pet: @pet, account: account_named(collaborator_name))
end

# rack_test doesn't run the JavaScript confirm prompt, so clicking the button submits it.
When("I try to remove {string}") do |pet_name|
  open_my_pets
  click_link pet_name
  click_button "Remove pet"
end
