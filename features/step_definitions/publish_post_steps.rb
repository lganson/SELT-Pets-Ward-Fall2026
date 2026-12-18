# frozen_string_literal: true

# Steps for issue #26: Publish a post.
# Cucumber step definitions: https://cucumber.io/docs/cucumber/step-definitions/

# Reuses published_post_for from make_offer_steps.rb (Cucumber loads every step file).
# "No accepted offer" just means we don't create a Booking for it.
Given("I have a published post {string} with no accepted offer") do |title|
  @post = published_post_for(@logged_in_account, title)
end

# The private post step doesn't set @post, so fall back to the newest post.
When("I press {string}") do |label|
  visit post_path(@post || Post.order(:created_at).last)
  click_button label
end

Then("{string} should appear on the Browse page") do |title|
  visit browse_path
  expect(page).to have_content(title)
end

Then("{string} should not appear on the Browse page") do |title|
  visit browse_path
  expect(page).not_to have_content(title)
end
