# frozen_string_literal: true

# Steps for issue #22, tagging a post with a service type.
# start_new_post is in features/support/post_form_helpers.rb.

When("I create a post with service type {string}") do |service_type|
  start_new_post
  select service_type, from: "Service type"
  select "Owner's home", from: "Place" # required since issue #21
  click_button "Create Post"
end

When("I create a post with no service type") do
  start_new_post
  click_button "Create Post"
end
