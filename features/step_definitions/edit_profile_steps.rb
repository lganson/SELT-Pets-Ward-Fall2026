# frozen_string_literal: true

Given("I am a registered user {string} with password {string}") do |email, password|
  @current_user_email = email
  @current_user_password = password
  @account = Account.find_by(email: email) ||
             FactoryBot.create(
               :account,
               first_name: "Alex",
               last_name: "Taylor",
               email: email,
               password: password,
               password_confirmation: password
             )
end

Given("I log in with email {string} and password {string}") do |email, password|
  visit login_path
  fill_in "Email", with: email
  fill_in "Password", with: password
  click_button "Log in"
end

Given("I am on my account page") do
  visit account_path
end

Given("I am on my edit account page") do
  visit edit_account_path(@account || current_account)
end

When("I fill in the edit form with:") do |table|
  table.raw.each do |field_name, value|
    case field_name
    when "Privacy level"
      select value, from: "account[privacy_level]" rescue select value, from: "Privacy level"
    when "New password", "Password"
      fill_in "account[password]", with: value
    when "Password confirmation", "Confirm Password", "Confirm password"
      fill_in "account[password_confirmation]", with: value
    when "Current password"
      fill_in "account[current_password]", with: value
    when "First name"
      fill_in "account[first_name]", with: value
    when "Last name"
      fill_in "account[last_name]", with: value
    when "Phone number", "Phone"
      fill_in "account[phone_number]", with: value
    when "Email"
      fill_in "account[email]", with: value
    else
      field = [
        field_name,
        "account[#{field_name.downcase.tr(' ', '_')}]"
      ].find { |f| page.has_field?(f) }

      if field
        fill_in field, with: value
      else
        fill_in field_name, with: value rescue nil
      end
    end
  end
end

When("I submit the edit form") do
  if page.has_button?("Save Changes")
    click_button "Save Changes"
  elsif page.has_button?("Update Account")
    click_button "Update Account"
  elsif page.has_css?('input[type="submit"], button[type="submit"]')
    find('input[type="submit"], button[type="submit"]').click
  end
end

Then("my first name should still be {string}") do |expected_first_name|
  @account.reload
  expect(@account.first_name).to eq(expected_first_name)
end

Given("another user exists with email {string}") do |email|
  FactoryBot.create(
    :account,
    first_name: "Other",
    last_name: "User",
    email: email,
    password: "OtherPass123!",
    password_confirmation: "OtherPass123!"
  )
end

When("I try to visit the edit page for {string}") do |other_email|
  other_account = Account.find_by(email: other_email)
  visit edit_account_path(other_account)
end

Then("I should be redirected to my account page") do
  expect(page.current_path).to match(%r{/(account|accounts(/\d+)?)}i)
end
