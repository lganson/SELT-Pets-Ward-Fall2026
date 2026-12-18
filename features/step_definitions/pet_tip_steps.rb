# frozen_string_literal: true

# Steps for issue #45, turning a chatbot answer into a pet tip post.
# Reuses the chatbot steps (chatbot_steps.rb), "I am logged in as" (login_steps.rb),
# account_named (make_offer_steps.rb) and "I should see {string}" (sign_up_steps.rb).

Given("the chatbot answered {string} to {string}") do |answer, question|
  step %(the chatbot will answer #{answer.inspect})
  step %(I ask the chatbot #{question.inspect})
end

When("I make it a pet tip post") do
  click_button "Make this a pet tip post"
end

Given("I started a pet tip post from the answer") do
  step "I make it a pet tip post"
end

Then("I should see a new pet tip post form with the title {string}") do |title|
  expect(page).to have_field("Title", with: title)
end

Then("the body should contain {string}") do |text|
  expect(find_field("Body").value).to include(text)
end

When("I change the body to {string}") do |body|
  fill_in "Body", with: body
end

When("I publish the post") do
  click_button "Publish tip"
end

When("I clear the body and publish") do
  fill_in "Body", with: ""
  step "I publish the post"
end

Then("I should see {string} on the pet tip post") do |text|
  expect(page).to have_css("#pet-tip", text: text)
end

Then("it should be labeled {string}") do |label|
  expect(page).to have_css("#pet-tip .badge", text: label)
end

Given("{string} posted the pet tip {string}") do |name, title|
  FactoryBot.create(:pet_tip, account: account_named(name), title: title)
end

When("I open Pet Tips") do
  within(".app-banner") { click_link "Pet Tips" }
end
