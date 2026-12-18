# frozen_string_literal: true

# Steps for issue #43, an owner reviewing the sitter of a settled booking.

def booking_between(owner_name, sitter_name, title)
  @owner_name = owner_name
  @post = published_post_for(account_named(owner_name), title)
  @sitter = account_named(sitter_name, owner: false, sitter: true)
  offer = FactoryBot.create(:offer, post: @post, caretaker_profile: @sitter.caretaker_profile)
  FactoryBot.create(:booking, offer: offer)
end

Given("{string} has a settled booking with {string}") do |owner_name, sitter_name|
  booking_between(owner_name, sitter_name, "Weekend care")
    .update!(settled_at: Time.current, payment_reference: "SIM-PAY-FEATURE00001")
end

Given("I have an unsettled booking with {string}") do |sitter_name|
  booking_between(@owner_name, sitter_name, "Dog walks")
end

# The owner clicks through to the booked post, as AGENTS.md rule 4 asks.
def open_booked_post
  click_link "My Posts"
  click_link @post.title
end

When("I give {string} {int} stars with the review {string}") do |_sitter_name, stars, text|
  open_booked_post
  select "#{stars} stars", from: "Rating"
  fill_in "Review", with: text
  click_button "Post review"
  expect(page).to have_content("Review posted")
end

When("I try to review {string}") do |_sitter_name|
  open_booked_post
end

# The owner opens the sitter's profile from their name in the post's offer list.
Then("their sitter profile should show {string}") do |text|
  click_link @sitter.first_name
  expect(page).to have_content(text)
end

Then("their average rating should be updated") do
  expect(page).to have_content("5 stars (1 review)")
end

# Other owners' settled bookings, reviewed with whole-star ratings that average to the given rating.
Given("{string} has an average rating of {float} from {int} reviews") do |sitter_name, average, count|
  sitter = account_named(sitter_name, owner: false, sitter: true)
  total = (average * count).round
  ratings = Array.new(count) { |i| (total / count) + (i < total % count ? 1 : 0) }
  ratings.each do |rating|
    offer = FactoryBot.create(:offer, caretaker_profile: sitter.caretaker_profile)
    FactoryBot.create(:review, rating: rating, booking: FactoryBot.create(:booking, :settled, offer: offer))
  end
end

Given("they offer on my new post {string}") do |title|
  new_post = published_post_for(account_named(@owner_name), title)
  FactoryBot.create(:offer, post: new_post, caretaker_profile: @sitter.caretaker_profile)
end

When("I view the offers on {string}") do |title|
  click_link "My Posts"
  click_link title
end
