# frozen_string_literal: true

# Steps for issue #27: Browse open care requests.

Given("there are {int} published posts with future dates") do |count|
  owner_acc = FactoryBot.create(:account, first_name: "Owner#{rand(1000..9999)}")
  owner_prof = owner_acc.pet_owner_profile
  pet = FactoryBot.create(:pet, pet_owner_profile: owner_prof, name: "Mowgli")

  count.times do |i|
    FactoryBot.create(
      :post,
      pet_owner_profile: owner_prof,
      pets: [ pet ],
      title: "Care Request #{i + 1}",
      visibility: "public",
      service_type: "sitting",
      place: "owner_home",
      start_date: Date.current + 5 + i,
      end_date: Date.current + 7 + i,
      quoted_price: (100 + (i * 20)).to_s,
      price_unit: "total"
    )
  end
end

When("I visit the Browse page") do
  within(".app-banner") do
    click_link "Browse"
  end
end

Then("I should see {int} cards with title, service type, dates, place, pets and quoted price") do |count|
  cards = all(".browse-card")
  expect(cards.size).to eq(count)

  cards.each do |card|
    expect(card.find(".browse-card-title").text).to be_present
    expect(card.find(".browse-card-service").text).to be_present
    expect(card.find(".browse-card-dates").text).to be_present
    expect(card.find(".browse-card-place").text).to be_present
    expect(card.find(".browse-card-pets").text).to be_present
    expect(card.find(".browse-card-price").text).to be_present
  end
end

Given("there is a private post {string}") do |title|
  owner_acc = FactoryBot.create(:account, first_name: "PrivateOwner#{rand(1000..9999)}")
  owner_prof = owner_acc.pet_owner_profile
  pet = FactoryBot.create(:pet, pet_owner_profile: owner_prof, name: "Shadow")

  FactoryBot.create(
    :post,
    pet_owner_profile: owner_prof,
    pets: [ pet ],
    title: title,
    visibility: "private",
    start_date: Date.current + 5,
    end_date: Date.current + 7
  )
end

Given("there is a published post {string} that ended yesterday") do |title|
  owner_acc = FactoryBot.create(:account, first_name: "PastOwner#{rand(1000..9999)}")
  owner_prof = owner_acc.pet_owner_profile
  pet = FactoryBot.create(:pet, pet_owner_profile: owner_prof, name: "Rusty")

  post = FactoryBot.create(
    :post,
    pet_owner_profile: owner_prof,
    pets: [ pet ],
    title: title,
    visibility: "public",
    start_date: Date.current + 5,
    end_date: Date.current + 7
  )
  post.update_columns(start_date: Date.current - 3, end_date: Date.current - 1)
end

Then("I should not see {string} or {string}") do |text1, text2|
  expect(page).not_to have_content(text1)
  expect(page).not_to have_content(text2)
end
