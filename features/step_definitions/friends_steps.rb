# frozen_string_literal: true

# Steps for issue #33, sending, accepting and removing friend requests.
# "I" is the account from log_in_as (@logged_in_account); "they" is @other_account.

def switch_to(account)
  click_link "Log out" if page.has_link?("Log out")
  log_in_as(account)
end

# Opens the Friends page from the banner's user menu, like a real user.
def open_friends_page
  within(".app-banner") { click_link "Friends" }
end

Given("{string} and {string} are friends") do |name, friend_name|
  @other_account = account_named(friend_name)
  FactoryBot.create(:friendship, :accepted, requester: account_named(name), addressee: @other_account)
end

Given("I have a pending friend request to {string}") do |name|
  @other_account = account_named(name)
  FactoryBot.create(:friendship, :pending, requester: @logged_in_account, addressee: @other_account)
end

# There is no member directory yet, so the first visit to a stranger's profile uses its URL,
# the same as "I visit the profile for" in view_profile_steps.rb.
When("I send a friend request to {string}") do |name|
  @other_account = account_named(name)
  visit public_profile_path(@other_account)
  click_button "Add friend"
end

When("{string} accepts it") do |name|
  me = @logged_in_account
  switch_to(account_named(name))
  open_friends_page
  within("#friend-requests li", text: me.name)  { click_button "Accept" }
  expect(page).to have_content("Friend request accepted")
  switch_to(me)
end

When("I remove {string} as a friend") do |name|
  open_friends_page
  within("#friends-list li", text: account_named(name).name) { click_button "Remove" }
end

# A pending request is listed under Sent requests, which links to their profile.
When("I visit their profile") do
  open_friends_page
  click_link @other_account.name
end

Then("{string} should appear on my Friends page") do |name|
  open_friends_page
  within("#friends-list") { expect(page).to have_content(account_named(name).name) }
end

Then("{string} should not appear on my Friends page") do |name|
  open_friends_page
  expect(page).to have_css("#friends-list")
  within("#friends-list") { expect(page).to have_no_content(account_named(name).name) }
end

Then("{string} should appear on their Friends page") do |name|
  switch_to(@other_account)
  open_friends_page
  within("#friends-list") { expect(page).to have_content(account_named(name).name) }
end

Then("I should see {string} instead of {string}") do |shown, hidden|
  expect(page).to have_content(shown)
  expect(page).to have_no_button(hidden)
  expect(page).to have_no_content(hidden)
end
