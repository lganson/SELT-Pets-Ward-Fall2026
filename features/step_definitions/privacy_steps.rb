# frozen_string_literal: true

# issue 16, privacy
def privacy_owner
  Account.find_by!(email: "mowgli_mom@example.com")
end

def view_mowgli_moms_profile_as(viewer_name)
  owner = privacy_owner
  click_link "Log out" if page.has_link?("Log out")
  log_in_as(viewer_name)
  visit public_profile_path(owner)
  # Make sure we really are on her profile, so the "should not see" checks mean something.
  expect(page).to have_content(owner.first_name)
end

When("I set my phone number to {string}") do |visibility|
  visit "/account/edit"
  fill_in "Phone number", with: "555-0100"
  select visibility, from: "Phone privacy"
  fill_in "Current password", with: "SecurePassword123!"
  click_button "Save Changes"
end

When("{string} views my profile") do |viewer_name|
  view_mowgli_moms_profile_as(viewer_name)
end

When("{string} views her profile") do |viewer_name|
  view_mowgli_moms_profile_as(viewer_name)
end

Then("he should see my phone number") do
  expect(page).to have_content("555-0100")
end

Then("he should not see her phone number") do
  expect(page).not_to have_content("555-0100")
end

Then("he should not see her address") do
  expect(page).not_to have_content("123 Main St")
end

Given("{string} has a private address") do |name|
  account = Account.find_by(email: "#{name.downcase}@example.com") ||
            FactoryBot.create(:account, first_name: name, email: "#{name.downcase}@example.com")
  # These writers will fail until address + per-field privacy exist on Account.
  account.update!(
    address: "123 Main St",
    address_privacy: "private",
    current_password: "SecurePassword123!"
  )
end

Given("{string} adds a phone number without choosing a setting") do |name|
  # find account if it exists, if not, create one
  account = Account.find_by(email: "#{name.downcase}@example.com") ||
            FactoryBot.create(:account, first_name: name, email: "#{name.downcase}@example.com")
  account.update!(
    phone_number: "555-0100",
    current_password: "SecurePassword123!"
  )
end

# --- Issue #156: each contact detail follows its own setting ---

# The labels on the Edit Profile privacy selects, mapped to the values Account stores.
DETAIL_PRIVACY_LABELS = { "Public" => "public", "Friends only" => "friends_only", "Private" => "private" }.freeze

Given("{string} has a public account") do |name|
  account_named(name).update!(privacy_level: "public", current_password: "SecurePassword123!")
end

Given("{string} set her email privacy to {string}") do |name, label|
  account_named(name).update!(email_privacy: DETAIL_PRIVACY_LABELS.fetch(label),
                              current_password: "SecurePassword123!")
end

# An accepted friendship with mowgli_mom (see friends_steps.rb for the same factory call).
Given("{string} is her friend") do |name|
  FactoryBot.create(:friendship, :accepted, requester: privacy_owner, addressee: account_named(name))
end

Given("I am logged in as {string}, who is not her friend") do |name|
  log_in_as(name)
  expect(privacy_owner.friends_with?(account_named(name))).to be false
end

# A friend clicks through from their Friends page. There is no member directory yet, so a
# non-friend uses the profile URL, the same as "I send a friend request to" in friends_steps.rb.
When("I open the profile of {string}") do |name|
  account = account_named(name)
  open_friends_page
  if page.has_link?(account.name)
    click_link account.name
  else
    visit public_profile_path(account)
  end
  # Make sure we really are on her profile, so "should not see" means something.
  expect(page).to have_css("h1", text: account.name)
end

Then("I should see her email") do
  expect(page).to have_content(privacy_owner.email)
end

Then("I should not see her email") do
  expect(page).to have_no_content(privacy_owner.email)
end
