# frozen_string_literal: true

# Steps for issue #97: edit a sitter profile, or leave an owner or sitter profile.

Given("I am logged in as {string} with an owner profile, {int} pet(s) and {int} post(s)") do |name, pet_count, post_count|
  account = account_named(name, owner: true, sitter: false)
  profile = account.pet_owner_profile
  pets = Array.new(pet_count) { |i| FactoryBot.create(:pet, pet_owner_profile: profile, name: "Pet #{i + 1}") }
  # A post needs at least one pet ("Choose at least one pet").
  post_count.times { |i| FactoryBot.create(:post, pet_owner_profile: profile, pets: [ pets.first ], title: "Post #{i + 1}") }
  log_in_as(account)
end

When("I edit my sitter profile and change my area to {string}") do |area|
  visit profile_path
  click_link "Edit sitter profile"
  fill_in "Area", with: area
  click_button "Update Sitter Profile"
end

When("I leave my sitter profile and confirm") do
  visit profile_path
  click_link "Leave sitter profile"
  click_button "Confirm"
end

When("I choose to leave my owner profile") do
  visit profile_path
  click_link "Leave owner profile"
end

When("I confirm") do
  click_button "Confirm"
end

# The flash ("Sitter profile removed") also says "Sitter", so check only the profile cards.
Then("my profile should not show a {string} tab") do |tab|
  visit profile_path
  expect(page).not_to have_css(".profile-card", text: tab)
end

Then("I should still be able to visit My Pets") do
  visit pets_path
  expect(page).to have_css("h1", text: "My Pets")
end
