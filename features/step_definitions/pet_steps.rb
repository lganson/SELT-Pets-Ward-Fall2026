# frozen_string_literal: true

# Step definitions for pet management features (issue #6).

# The account factory signs up as a pet owner, so this account has an owner profile.
Given("I am logged in with an owner profile") do
  @owner = create(:account, first_name: "mowgli_mom", email: "mowgli_mom@example.com")
  log_in_as(@owner)
end

When("I add a pet named {string} with species {string}") do |name, species|
  visit new_pet_path
  fill_in "Name", with: name
  fill_in "Species", with: species
  click_button "Add pet"
end

When("I add a pet with species {string} and no name") do |species|
  visit new_pet_path
  fill_in "Species", with: species
  click_button "Add pet"
end

Then("I should see {string} on My Pets") do |name|
  expect(page).to have_current_path(pets_path)
  expect(page).to have_css("h1", text: "My Pets")
  expect(page).to have_content(name)
end

# --- Managing a pet (issue #20) ---

Given("I own a pet named {string}") do |name|
  @pet = create(:pet, name: name, pet_owner_profile: @logged_in_account.pet_owner_profile)
end

Given("{string} owns a pet named {string}") do |owner_name, pet_name|
  owner = Account.find_by(email: "#{owner_name.downcase}@example.com") ||
          create(:account, first_name: owner_name, email: "#{owner_name.downcase}@example.com")
  @pet = create(:pet, name: pet_name, pet_owner_profile: owner.pet_owner_profile)
end

When("I change her care notes to {string}") do |notes|
  visit pets_path
  click_link @pet.name
  click_link "Edit pet"
  fill_in "Care notes", with: notes
  click_button "Save pet"
end

Then("I should see {string} on her page") do |content|
  expect(page).to have_current_path(pet_path(@pet))
  expect(page).to have_content(content)
end

# The browser confirm prompt is JavaScript, which the default Cucumber driver
# doesn't run, so clicking the button counts as confirming.
When("I remove {string} and confirm") do |name|
  visit pets_path
  click_link name
  click_button "Remove pet"
end

# Checks only the My Pets list, since the banner ("mowgli_mom") and the
# "Mowgli was removed" flash can still contain the pet's name.
Then("I should not see {string} on My Pets") do |name|
  expect(page).to have_current_path(pets_path)
  within("main") do
    expect(page).to have_css("h1", text: "My Pets")
    expect(page).not_to have_content(name)
  end
end

# Uses the pet created earlier in the scenario, so pets with the same name
# (even across different owners) can't be mixed up.
When("I visit the edit page for {string}") do |name|
  expect(@pet.name).to eq(name)
  visit edit_pet_path(@pet)
end
