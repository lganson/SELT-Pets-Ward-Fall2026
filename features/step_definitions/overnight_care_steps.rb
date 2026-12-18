# frozen_string_literal: true

# Steps for issue #39: requesting overnight stays separately from daytime care tasks.

When("I add overnight care with the instructions {string}") do |instructions|
  click_link "My Posts"
  click_link "Weekend care"
  click_link "Edit post"
  check "Overnight stay"
  fill_in "Overnight instructions", with: instructions
  click_button "Update Post"
end

When("I add overnight care to {string}") do |title|
  click_link "My Posts"
  click_link title
  click_link "Edit post"
  check "Overnight stay"
  click_button "Update Post"
end

Then("overnight care should be listed separately from daytime tasks") do
  overnight_section = find("#overnight-care-section")
  expect(overnight_section).to have_content("Overnight: 2 nights")
  expect(page).to have_no_css("#post-care-tasks-list #overnight-care-section")
end
