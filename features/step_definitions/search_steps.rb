# frozen_string_literal: true

# Steps for issue #46: Search care requests.

Given("there are published posts {string} and {string}") do |title1, title2|
  owner = account_named("browse_owner")
  published_post_for(owner, title1)
  published_post_for(owner, title2)
end

Given("I am not their friend") do
  expect(post_owner.friends_with?(@logged_in_account)).to be(false)
end

When("I search for {string}") do |keyword|
  within(".app-banner") do
    click_link "Browse"
  end
  fill_in "Search care requests", with: keyword
  click_button "Search"
end
