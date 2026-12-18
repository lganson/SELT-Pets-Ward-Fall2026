# frozen_string_literal: true

Given("I have a post {string} for my pet {string}") do |post_title, pet_name|
  profile = @logged_in_account.pet_owner_profile ||
            FactoryBot.create(:pet_owner_profile, account: @logged_in_account)
  pet = Pet.find_by(name: pet_name, pet_owner_profile: profile) ||
        FactoryBot.create(:pet, name: pet_name, pet_owner_profile: profile)
  @post = FactoryBot.create(
    :post,
    title: post_title,
    pet_owner_profile: profile,
    pets: [ pet ],
    start_date: Date.current + 2,
    end_date: Date.current + 5,
    service_type: "sitting",
    place: "owner_home"
  )
end

When("I go to My Posts") do
  within(".app-banner") do
    click_link "My Posts"
  end
end

Then("{string} should be in a card with its dates, service type, place and pets") do |title|
  post = Post.find_by!(title: title)
  card = find(".post-card", text: title)
  expect(card[:class].to_s.split).to include("card")
  expect(card).to have_content(post.date_range_text)
  expect(card).to have_content(post.service_type_name)
  expect(card).to have_content(post.place_text)
  post.pets.each do |pet|
    expect(card).to have_content(pet.name)
  end
end

When("I open {string} from My Posts") do |title|
  unless current_path == posts_path
    within(".app-banner") { click_link "My Posts" }
  end
  click_link title
end

Then("{string}, {string} and {string} should be buttons") do |btn1, btn2, btn3|
  [ btn1, btn2, btn3 ].each do |label|
    element = find(:link_or_button, label)
    expect(element[:class].to_s.split).to include("btn")
  end
end
