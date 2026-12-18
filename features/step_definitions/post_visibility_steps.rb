# frozen_string_literal: true

# Steps for issue #35, who can see a friends-only post.
# "they" and "their" mean the post's owner (@post's account), or the sitter in the step before.
# Reuses account_named and published_post_for (make_offer_steps.rb), log_in_as (login_steps.rb),
# "I visit the Browse page" (browse_steps.rb), "I visit that post's page" (private_post_steps.rb) and
# "I am logged in as {string}, their friend" / "not their friend" (comment_steps.rb, issue #36).

def post_owner
  @post.pet_owner_profile.account
end

Given("{string} has a friends-only post {string}") do |name, title|
  @post = published_post_for(account_named(name), title)
  @post.update!(visibility: "friends_only")
end

# The sitter offered while the post was public, the owner accepted, and then the owner
# switched the post to friends-only. Booking.accept! is the same call accept_offer_steps.rb uses.
Given("{string} is the booked sitter but not their friend") do |name|
  @sitter = account_named(name, owner: false, sitter: true)
  @post.update!(visibility: "public")
  offer = FactoryBot.create(:offer, post: @post, caretaker_profile: @sitter.caretaker_profile)
  Booking.accept!(offer)
  @post.update!(visibility: "friends_only")
  expect(post_owner.friends_with?(@sitter)).to be(false)
end

# The sitter opens the post from My Bookings in the banner, like a real user (AGENTS.md rule 4).
When("{string} visits that post's page") do |name|
  log_in_as(account_named(name))
  within(".app-banner") { click_link "My Bookings" }
  click_link @post.title
end

Then("they should see {string}") do |content|
  expect(page).to have_content(content)
end
