# frozen_string_literal: true

# Steps for issue #24, free-text instructions on a post.

Given("I own a pet {string} with care notes {string}") do |name, notes|
  @pet = create(:pet, name: name, care_notes: notes, pet_owner_profile: @logged_in_account.pet_owner_profile)
end

Given("I have a post {string} for {string}") do |title, pet_name|
  expect(@pet.name).to eq(pet_name)
  @post = create(:post, title: title, pet_owner_profile: @logged_in_account.pet_owner_profile, pets: [ @pet ])
end

When("I add the instructions {string} to {string}") do |text, title|
  visit posts_path
  click_link title
  click_link "Edit post"
  fill_in "Instructions", with: text
  click_button "Update Post"
end

When("I enter instructions longer than 2,000 characters") do
  visit posts_path
  click_link @post.title
  click_link "Edit post"
  fill_in "Instructions", with: "a" * 2001
  click_button "Update Post"
end

# Updating redirects to My Posts, so open the post from the list like an owner would.
Then("the post page should show {string}") do |text|
  visit posts_path
  click_link @post.title
  expect(page).to have_content(text)
end
