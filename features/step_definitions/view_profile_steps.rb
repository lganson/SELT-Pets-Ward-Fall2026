# frozen_string_literal: true

# steps for issue 29, viewiing another users owner or sitter profile

def profile_account_named(name)
  email = "#{name.downcase}@example.com"
  Account.find_by(email: email) ||
    create(:account, first_name: name, email: email)
end

Given("{string} has a sitter profile with the bio {string}") do |name, bio|
  FactoryBot.create(:caretaker_profile, account: profile_account_named(name), bio: bio)
end

Given("{string} has a public profile with a private phone number") do |name|
  profile_account_named(name).update!(
    privacy_level: "public",
    phone_number: "555-0199",
    phone_privacy: "private",
    current_password: "SecurePassword123!"
    )
end

When("I visit the profile for {string}") do |name|
  @viewed_account = profile_account_named(name)
  visit public_profile_path(@viewed_account)
end

Then("I should not see their phone number") do
  expect(page).to have_content(@viewed_account.first_name)
  expect(page).not_to have_content("555-0199")
end
