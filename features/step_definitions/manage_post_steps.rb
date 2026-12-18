# frozen_string_literal: true

# Steps for managing posts.

def create_post_for(account, title)
  profile = account.pet_owner_profile
  pet = FactoryBot.create(:pet, pet_owner_profile: profile, name: "Mowgli")
  FactoryBot.create(:post, title: title, pet_owner_profile: profile, pets: [ pet ])
end

Given "I have a post titled {string}" do |title|
  @post = create_post_for(@logged_in_account, title)
end

Given "{string} has a post {string}" do |name, title|
  owner = Account.find_by(email: "#{name.downcase}@example.com") ||
          FactoryBot.create(:account, first_name: name, email: "#{name.downcase}@example.com")
  @post = create_post_for(owner, title)
end

When("I change the title to {string}") do |title|
  visit posts_path
  click_link @post.title
  click_link "Edit post"
  fill_in "Title", with: title
  click_button "Update Post"
end

When("I delete it and confirm") do
  visit posts_path
  click_link @post.title
  click_button "Delete post"
end

# Issue #155
Given("{string} has a pending offer on {string}") do |name, title|
  sitter = account_named(name, owner: false, sitter: true)
  FactoryBot.create(:offer, post: Post.find_by!(title: title), caretaker_profile: sitter.caretaker_profile)
end

# The owner deleting it is covered by "Owner deletes a post"; this sets up what the sitter sees afterwards.
Given("{string} deleted {string}") do |_name, title|
  Post.find_by!(title: title).destroy
end

# Clicks Dismiss on that offer's card on My Offers.
When("I dismiss the withdrawn offer for {string}") do |title|
  within("li", text: "Withdrawn: the owner deleted #{title}") { click_button "Dismiss" }
end

# Turbo shows data-turbo-confirm in a browser dialog. Rack::Test can't show dialogs, so this reads the text it would show.
Then("the delete confirmation should say {string}") do |text|
  form = find_button("Delete post").ancestor("form")
  expect(form["data-turbo-confirm"]).to eq(text)
end

Then("I should see {string} under My Posts") do |title|
  visit posts_path
  expect(page).to have_content("My Posts")
  expect(page).to have_content(title)
end

Then("I should not see {string} under My Posts") do |title|
  visit posts_path
  expect(page).to have_content("My Posts")
  expect(page).to have_no_link(title)
end

When("I visit the edit page for the post {string}") do |title|
  visit edit_post_path(Post.find_by!(title: title))
end

# Issue #99: keep unsaved post edits when adding a care task.
Given("I have a post {string}") do |title|
  @post = create_post_for(@logged_in_account, title)
end

Given("I am editing {string}") do |title|
  click_link "My Posts"
  click_link title
  click_link "Edit post"
end

# Types into the title without pressing "Update Post".
When("I type the title {string}") do |title|
  fill_in "Title", with: title
end

When("I add the care task {string} from the post form") do |name|
  within(".new-care-task-section") do
    select "Mowgli", from: "Pet"
    fill_in "Task Name", with: name
    fill_in "Times per day", with: 1
    click_button "Add Care Task"
  end
end

Then("the post form should still show the title {string}") do |title|
  expect(page).to have_field("Title", with: title)
end

Then("the care task {string} should be listed") do |name|
  within("#post-care-tasks-list") do
    expect(page).to have_content(name)
  end
end

Given("I have a post {string} with the care task {string}") do |title, name|
  @post = create_post_for(@logged_in_account, title)
  @post.care_tasks << FactoryBot.create(:care_task, pet: @post.pets.first, name: name, times_per_day: 1)
end

When("I rename the care task {string} to {string}") do |name, new_name|
  within("#post-care-tasks-list li", text: name) { click_button "Edit" }
  fill_in "Task", with: new_name
  click_button "Update Care Task"
end

Then("the care task {string} should not be listed") do |name|
  expect(page).not_to have_css("#post-care-tasks-list", text: name)
end

When("I leave the page without saving") do
  click_link "Cancel and return to post"
end

Then("my post should still be called {string}") do |title|
  expect(@post.reload.title).to eq(title)
end
