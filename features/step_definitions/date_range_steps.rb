# frozen_string_literal: true

# Steps for issue #19, a care request covering a start and end date.

Given("today is {string}") do |date|
  travel_to Date.parse(date)
end

# Issue #158: a Central wall-clock time, e.g. "2026-12-20 19:00". After 6pm it is already tomorrow in UTC.
Given("it is {string} Central time") do |time|
  travel_to central_time(time)
end

# Reaches the new post form through the banner, like a real owner would.
When("I create a post from {string} to {string}") do |start_date, end_date|
  profile = @logged_in_account.pet_owner_profile
  pet = FactoryBot.create(:pet, pet_owner_profile: profile, name: "Mowgli")

  click_link "My Posts"
  click_link "New post"
  fill_in "Title", with: "Vacation care"
  check pet.name
  fill_in "Start date", with: start_date
  fill_in "End date", with: end_date
  select "Sitting", from: "Service type" # required since issue #22
  select "Owner's home", from: "Place" # required since issue #21
  click_button "Create Post"
end

Then("the post should show {string}") do |text|
  click_link "Vacation care"
  expect(page).to have_content(text)
end
