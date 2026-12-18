# frozen_string_literal: true

# Step definitions for remember me (issue #14).
# Builds on "I am a registered user {string}" from login_steps.rb.
module RememberMeHelpers
  def log_in_with_form(remember:)
    visit login_path
    fill_in "Email", with: @registered_user.email
    fill_in "Password", with: @user_password
    remember ? check("Remember me") : uncheck("Remember me")
    click_button "Log in"
  end

  # Closing the browser drops session cookies but keeps persistent ones like remember_me.
  def close_browser
    jar = page.driver.browser.current_session.cookie_jar
    jar.to_hash.each_key { |name| jar.delete(name) unless name == "remember_me" }
  end
end

World(RememberMeHelpers)

Given("I logged in with {string} checked") do |_checkbox|
  log_in_with_form(remember: true)
end

Given("I logged in without {string} checked") do |_checkbox|
  log_in_with_form(remember: false)
end

When("I close the browser and return {int} days later") do |days|
  close_browser
  travel_to days.days.from_now
  visit account_path
end

When("I close the browser and return") do
  close_browser
  visit account_path
end

When("I return {int} days later and visit My Account") do |days|
  travel_to days.days.from_now
  visit account_path
end

Then("I should still be logged in") do
  expect(page).to have_content("Logged in as #{@registered_user.first_name}")
end

Then("I should be on the login page") do
  expect(page).to have_current_path(login_path)
end
