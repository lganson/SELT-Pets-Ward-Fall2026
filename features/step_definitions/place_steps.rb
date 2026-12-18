# frozen_string_literal: true

# Steps for issue #21, naming where care happens.
# start_new_post is in features/support/post_form_helpers.rb.

def create_post_at(place, name: nil, address: nil)
  start_new_post
  select "Sitting", from: "Service type"
  select place, from: "Place"
  fill_in "Boarding site name", with: name if name
  fill_in "Boarding site address", with: address if address
  click_button "Create Post"
end

When("I create a post with place {string}") do |place|
  create_post_at(place)
end

When("I create a post with place {string}, name {string} and address {string}") do |place, name, address|
  create_post_at(place, name: name, address: address)
end

When("I create a post with place {string} and no address") do |place|
  create_post_at(place, name: "Happy Paws")
end
