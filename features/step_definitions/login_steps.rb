# frozen_string_literal: true

# Reusable authentication helper methods for Cucumber steps
module LoginHelpers
  # Logs in as the specified user, creating the user record if it does not yet exist.
  def log_in_as(user, password = "SecurePassword123!")
    account = if user.is_a?(Account)
                user
    else
                email = user.to_s.include?("@") ? user.to_s : "#{user.to_s.downcase}@example.com"
                Account.find_by(email: email) ||
                  FactoryBot.create(
                    :account,
                    first_name: user.to_s,
                    email: email,
                    password: password,
                    password_confirmation: password
                  )
    end

    # Remember who "I" am so later steps (e.g. "I own a pet named ...") can find this account.
    @logged_in_account = account
    visit login_path
    fill_in_login_credentials(account.email, password)
  end

  # Fills in login credentials using email and password.
  def fill_in_login_credentials(email, password)
    fill_in "Email", with: email
    fill_in "Password", with: password

    if page.has_button?("Log in")
      click_button "Log in"
    elsif page.has_button?("Log In")
      click_button "Log In"
    elsif page.has_css?('input[type="submit"], button[type="submit"]')
      find('input[type="submit"], button[type="submit"]').click
    end
  end
end

World(LoginHelpers)

Given("I am a registered user {string}") do |name|
  @user_password = "SecurePassword123!"
  email = name.include?("@") ? name : "#{name.downcase}@example.com"
  @registered_user = Account.find_by(email: email) ||
                     FactoryBot.create(
                       :account,
                       first_name: name,
                       email: email,
                       password: @user_password,
                       password_confirmation: @user_password
                     )
end

When("I log in with the correct password") do
  visit login_path
  fill_in_login_credentials(@registered_user.email, @user_password)
end

When("I log in with the password {string}") do |password|
  visit login_path
  email = @registered_user ? @registered_user.email : "mowgli_mom@example.com"
  fill_in_login_credentials(email, password)
end

When("I follow {string}") do |link_text|
  click_link_or_button link_text
end

Then("I should be on the home page") do
  expect([ root_path, "/" ]).to include(current_path)
end

Then("I should not be logged in") do
  expect(page).to have_content("Log in")
  expect(page).not_to have_content("Log out")
  expect(page).not_to have_content("Logged in as")
end

# Reusable log_in_as step definitions for subsequent features
Given("I log in as {string}") do |user|
  log_in_as(user)
end

Given("log in as {string}") do |user|
  log_in_as(user)
end

Given("I am logged in as {string}") do |user|
  log_in_as(user)
end
