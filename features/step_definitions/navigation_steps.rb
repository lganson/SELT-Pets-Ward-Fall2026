# frozen_string_literal: true

# Steps for reaching pages through links instead of typed URLs.

Given("I have a private post {string}") do |title|
  profile = @logged_in_account.pet_owner_profile
  pet = FactoryBot.create(:pet, pet_owner_profile: profile)
  FactoryBot.create(:post, title: title, pet_owner_profile: profile, pets: [ pet ])
end

Then("I should be on the page for post {string}") do |title|
  expect(page).to have_current_path(post_path(Post.find_by!(title: title)))
end

Then("the banner should not have a {string} link") do |text|
  within(".app-banner") { expect(page).not_to have_link(text) }
end

When("I visit the My Pets page") do
  within(".app-banner") { click_link "My Pets" }
end

When("I visit the My Posts page") do
  within(".app-banner") { click_link "My Posts" }
end

When("I visit the My Bookings page") do
  within(".app-banner") { click_link "My Bookings" }
end

When("I visit the Profile page") do
  within(".app-banner") { click_link "My Profile" }
end

Then("I should see links to Browse, My Pets, My Posts, My Offers, My Bookings, Profile and Log out") do
  within(".app-banner") do
    expect(page).to have_link("Browse")
    expect(page).to have_link("My Pets")
    expect(page).to have_link("My Posts")
    expect(page).to have_link("My Offers")
    expect(page).to have_link("My Bookings")
    expect(page).to have_link("Profile", exact: false)
    expect(page).to have_link("Log out")
  end
end

Given("I am not logged in") do
  Capybara.reset_sessions!
  visit root_path
end

When("I visit the home page") do
  visit root_path
end

Then("I should see {string} and {string}") do |text1, text2|
  within(".app-banner") do
    expect(page).to have_content(text1)
    expect(page).to have_content(text2)
  end
end
