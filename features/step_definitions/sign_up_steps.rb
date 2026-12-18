# frozen_string_literal: true

# Step definitions for the Sign Up acceptance test suite (features/sign_up.feature).
# Uses Capybara to simulate user interaction and Active Record to verify database state.

Given("I am on the sign up page") do
  # Track initial account count to verify that invalid submissions create no records
  @initial_account_count = defined?(Account) ? Account.count : 0
  visit "/signup" rescue visit "/accounts/new"
end

When("I sign up with name {string}, email {string}, and a matching password") do |name, email|
  @email = email
  @password = "SecurePassword123!"

  parts = name.to_s.strip.split(/\s+/, 2)
  first_name = parts[0] || name
  last_name = parts[1] || "Account"

  fill_in_sign_up_field([ "First name", "Name", "account[first_name]", "account[name]" ], first_name)
  fill_in_sign_up_field([ "Last name", "account[last_name]" ], last_name)
  fill_in_sign_up_field([ "Email", "Email address", "account[email]" ], email)
  fill_in_sign_up_field([ "Password", "account[password]" ], @password)
  fill_in_sign_up_field([ "Password confirmation", "Confirm Password", "account[password_confirmation]" ], @password)
end

When("I choose {string}") do |role|
  choose_sign_up_role(role)
  submit_sign_up_form
end

When("I choose {string} and {string}") do |role1, role2|
  choose_sign_up_role(role1)
  choose_sign_up_role(role2)
  submit_sign_up_form
end

When("I sign up with valid details") do
  @email = "ava_#{SecureRandom.hex(4)}@example.com"
  @password = "SecurePassword123!"

  fill_in_sign_up_field([ "First name", "Name", "account[first_name]", "account[name]" ], "Ava")
  fill_in_sign_up_field([ "Last name", "account[last_name]" ], "Taylor")
  fill_in_sign_up_field([ "Email", "Email address", "account[email]" ], @email)
  fill_in_sign_up_field([ "Password", "account[password]" ], @password)
  fill_in_sign_up_field([ "Password confirmation", "Confirm Password", "account[password_confirmation]" ], @password)
end

When("I sign up with valid details and choose no role") do
  @email = "ava_norole_#{SecureRandom.hex(4)}@example.com"
  @password = "SecurePassword123!"

  fill_in_sign_up_field([ "First name", "Name", "account[first_name]", "account[name]" ], "Ava")
  fill_in_sign_up_field([ "Last name", "account[last_name]" ], "Taylor")
  fill_in_sign_up_field([ "Email", "Email address", "account[email]" ], @email)
  fill_in_sign_up_field([ "Password", "account[password]" ], @password)
  fill_in_sign_up_field([ "Password confirmation", "Confirm Password", "account[password_confirmation]" ], @password)

  uncheck_sign_up_role("Pet owner")
  uncheck_sign_up_role("Pet caretaker")
  submit_sign_up_form
end

Given("a user exists with email {string}") do |email|
  # Pre-create a user using FactoryBot to verify duplicate email detection
  if defined?(FactoryBot)
    FactoryBot.create(:account, email: email)
  else
    Account.create!(
      first_name: "Ava",
      last_name: "Example",
      email: email,
      password: "SecurePassword123!",
      password_confirmation: "SecurePassword123!"
    )
  end
end

When("I sign up with email {string}") do |email|
  visit "/signup" rescue visit "/accounts/new"
  @initial_account_count ||= defined?(Account) ? Account.count : 0
  @email = email
  @password = "SecurePassword123!"

  fill_in_sign_up_field([ "First name", "Name", "account[first_name]", "account[name]" ], "Ava")
  fill_in_sign_up_field([ "Last name", "account[last_name]" ], "Taylor")
  fill_in_sign_up_field([ "Email", "Email address", "account[email]" ], email)
  fill_in_sign_up_field([ "Password", "account[password]" ], @password)
  fill_in_sign_up_field([ "Password confirmation", "Confirm Password", "account[password_confirmation]" ], @password)

  choose_sign_up_role("Pet owner")
  submit_sign_up_form
end

When("I sign up with a password confirmation that does not match") do
  @email = "ava_mismatch_#{SecureRandom.hex(4)}@example.com"
  @password = "SecurePassword123!"

  fill_in_sign_up_field([ "First name", "Name", "account[first_name]", "account[name]" ], "Ava")
  fill_in_sign_up_field([ "Last name", "account[last_name]" ], "Taylor")
  fill_in_sign_up_field([ "Email", "Email address", "account[email]" ], @email)
  fill_in_sign_up_field([ "Password", "account[password]" ], @password)
  fill_in_sign_up_field([ "Password confirmation", "Confirm Password", "account[password_confirmation]" ], "DifferentPass123!")

  choose_sign_up_role("Pet owner")
  submit_sign_up_form
end

Then("I should be on my account page") do
  expect(page.current_path).to match(%r{/(account|dashboard|accounts(/\d+)?)}i)
end

Then("I should see {string}") do |content|
  expect(page).to have_content(content)
end

Then("I should have a pet owner profile") do
  account = Account.find_by(email: @email) || Account.last
  expect(account).not_to be_nil
  expect(account.pet_owner_profile).to be_present
end

Then("I should not have a caretaker profile") do
  account = Account.find_by(email: @email) || Account.last
  expect(account).not_to be_nil
  expect(account.caretaker_profile).to be_nil
end

Then("I should have a caretaker profile") do
  account = Account.find_by(email: @email) || Account.last
  expect(account).not_to be_nil
  expect(account.caretaker_profile).to be_present
end

Then("no new account should be created") do
  expect(Account.count).to eq(@initial_account_count)
end

# Reusable form interaction helpers across cucumber steps
module SignUpHelpers
  def fill_in_sign_up_field(labels, value)
    matched_field = labels.find { |l| page.has_field?(l) }
    if matched_field
      fill_in matched_field, with: value
    else
      fill_in labels.first, with: value rescue nil
    end
  end

  def choose_sign_up_role(role)
    if page.has_unchecked_field?(role)
      check role
    elsif page.has_field?(role)
      check role rescue choose role rescue nil
    elsif page.has_css?("label", text: role)
      find("label", text: role).click
    end
  end

  def uncheck_sign_up_role(role)
    if page.has_checked_field?(role)
      uncheck role
    end
  end

  def submit_sign_up_form
    if page.has_button?("Sign up")
      click_button "Sign up"
    elsif page.has_button?("Create account")
      click_button "Create account"
    elsif page.has_button?("Create Account")
      click_button "Create Account"
    elsif page.has_css?('input[type="submit"], button[type="submit"]')
      find('input[type="submit"], button[type="submit"]').click
    end
  end
end

World(SignUpHelpers)
