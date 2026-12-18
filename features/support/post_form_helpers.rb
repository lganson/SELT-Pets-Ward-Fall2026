# frozen_string_literal: true

# Shared by post feature steps (#22, #21): opens the new post form through the banner and
# fills in the fields every post needs, so each story's steps only set what they test.
module PostFormHelpers
  def start_new_post(title: "Vacation care")
    profile = @logged_in_account.pet_owner_profile
    pet = FactoryBot.create(:pet, pet_owner_profile: profile, name: "Mowgli")

    click_link "My Posts"
    click_link "New post"
    fill_in "Title", with: title
    check pet.name
    fill_in "Start date", with: Date.current + 7
    fill_in "End date", with: Date.current + 9
  end
end

World(PostFormHelpers)
