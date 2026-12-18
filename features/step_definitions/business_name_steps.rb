# frozen_string_literal: true

# Steps for issue #98: a business shows its name on its sitter profile.

When("I create a sitter profile with the business name {string}") do |business_name|
  visit new_sitter_profile_path
  fill_in "Business name", with: business_name
  fill_in "Bio", with: "Boarding for dogs and cats"
  click_button "Create Sitter Profile"
end

When("I create a sitter profile without a business name") do
  visit new_sitter_profile_path
  fill_in "Bio", with: "I love dogs"
  click_button "Create Sitter Profile"
end

# Uses the :business trait in spec/factories/caretaker_profiles.rb, with the name overridden.
Given("{string} has a sitter profile with the business name {string}") do |name, business_name|
  FactoryBot.create(:caretaker_profile, :business,
                    account: profile_account_named(name),
                    business_name: business_name)
end

Then("my profile should show {string}") do |content|
  visit profile_path
  expect(page).to have_content(content)
end
