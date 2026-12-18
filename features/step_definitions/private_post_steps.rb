# frozen_string_literal: true

# steps for issue 17, drafting posts
def logged_in_owner
  Account.find_by!(email: "mowgli_mom@example.com")
end

Given("I own pets {string} and {string}") do |first, second|
  profile = logged_in_owner.pet_owner_profile
  # FactoryBot builds a Pet using the defaults in
  @owned_pets = [
    FactoryBot.create(:pet, pet_owner_profile: profile, name: first, species: "Cat"),
    FactoryBot.create(:pet, pet_owner_profile: profile, name: second, species: "Dog")
  ]
end

When("I create a post titled {string} for both pets") do |title|
  visit new_post_path
  # find the text box label that says "Title" and type the title of the post into it.
  fill_in "Title", with: title
  # .first and .second pull the 1st and 2nd pet
  check @owned_pets.first.name
  check @owned_pets.second.name
  # posts need a date range since issue #19
  fill_in "Start date", with: Date.current + 7
  fill_in "End date", with: Date.current + 9
  select "Sitting", from: "Service type" # required since issue #22
  select "Owner's home", from: "Place" # required since issue #21
  click_button "Create Post"
end

When("I create a post titled {string} with no pets selected") do |title|
  visit new_post_path
  fill_in "Title", with: title
  click_button "Create Post"
end

Then("I should see {string} under My Posts marked {string}") do |title, marked_private|
  visit posts_path
  expect(page).to have_content("My Posts")
  expect(page).to have_content(title)
  expect(page).to have_content(marked_private)
end

Given("{string} has a private post {string}") do |name, title|
  owner = FactoryBot.create(:account, first_name: name, email: "#{name.downcase}@example.com")
  # post needs at least one pet, so give the owner one
  pet = FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli")
  # save the post so next step knows which page to open.
  @post = FactoryBot.create(:post, title: title, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ])
end

When("I visit that post's page") do
  # builds out /posts/<post id>
  visit post_path(@post)
end
