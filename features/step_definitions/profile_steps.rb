def create_account_named(name, owner: false, sitter: false)
  account = FactoryBot.create(
    :account,
    first_name: name,
    email: "#{name}@example.com"
  )
  # Account creation implementation wont let user save acc with no role, so destroy
  # if not either sitter or owner
  # Use safe navigation operator: "Safe Navigation Operator.
  # Introduced in Ruby 2.3.0, it lets you call methods on
  # objects without worrying that the object may be nil"
  # Source: https://stackoverflow.com/questions/36812647/what-does-ampersand-dot-mean-in-ruby
  account.pet_owner_profile&.destroy unless owner
  account.create_caretaker_profile! if sitter
  account.reload
end

Given("I am logged in as {string} with no profiles") do |name|
  log_in_as(create_account_named(name))
end

Given("I am logged in with only a sitter profile") do
  log_in_as(create_account_named("sitter_user", sitter: true))
end

When("I create an owner profile") do
  visit new_owner_profile_path
  click_button "Create Owner Profile"
end

When("I create a sitter profile with a bio, the services I offer and my area") do
  visit new_sitter_profile_path
  fill_in "Bio", with: "I love dogs"
  fill_in "Services", with: "Walking, Feeding"
  fill_in "Area", with: "Iowa City"
  click_button "Create Sitter Profile"
end

When("I visit the new post page") do
  visit new_post_path
end

# Capybara built in expect and have content tests
# source(s): https://stackoverflow.com/questions/19798106/rails-capybara-syntax-for-expect
# https://docs.rubocop.org/rubocop-capybara/latest/cops_capybara_rspec.html
Then("I should be able to visit My Pets") do
  visit pets_path
  expect(page).to have_current_path(pets_path)
end

Then("my profile should show both {string} and {string} tabs") do |first, second|
  visit profile_path
  expect(page).to have_content(first)
  expect(page).to have_content(second)
end
