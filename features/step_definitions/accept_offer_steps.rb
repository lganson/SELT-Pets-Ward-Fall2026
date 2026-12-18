# frozen_string_literal: true

# Steps for issue #31, the owner accepting or declining offers on a published post.

def offer_from(name, post: @post)
  FactoryBot.create(:offer, post: post, caretaker_profile: account_named(name, owner: false, sitter: true).caretaker_profile)
end

def offer_item(name)
  find("#post-offers li", text: name)
end

Given("my post {string} has offers from {string} and {string}") do |title, first, second|
  @post = published_post_for(@logged_in_account, title)
  offer_from(first)
  offer_from(second)
end

Given("my post {string} has an offer from {string}") do |title, name|
  @post = published_post_for(@logged_in_account, title)
  offer_from(name)
end

Given("my post {string} has an accepted offer") do |title|
  @post = published_post_for(@logged_in_account, title)
  Booking.accept!(offer_from("sam_sits"))
  visit post_path(@post)
end

When("I accept the offer from {string}") do |name|
  visit post_path(@post)
  within(offer_item(name)) { click_button "Accept" }
end

When("I decline the offer from {string}") do |name|
  @offer_name = name
  visit post_path(@post)
  within(offer_item(name)) { click_button "Decline" }
end

When("I try to accept an offer on {string}") do |title|
  @post = published_post_for(account_named("mowgli_mom"), title)
  offer = offer_from("sam_sits")
  # No Accept button is shown to a non-owner, so send the request the button would send.
  page.driver.submit :post, offer_booking_path(offer), {}
end

Then("the post should be {string}") do |status|
  expect(page).to have_css("#post-status", text: status)
end

Then("the offer from {string} should be {string}") do |name, status|
  expect(offer_item(name)).to have_content(status)
end

Then("the offer should be {string}") do |status|
  expect(offer_item(@offer_name)).to have_content(status)
end

Then("the post should still be open") do
  expect(page).to have_css("#post-status", text: "Open")
end

Then("{string} should no longer take offers") do |title|
  Capybara.reset_session! # look as another sitter
  log_in_as(account_named("kaa_cares", owner: false, sitter: true))
  visit post_path(Post.find_by!(title: title))
  expect(page).to have_content("This post is booked")
  expect(page).to have_no_button("Send offer")
end
