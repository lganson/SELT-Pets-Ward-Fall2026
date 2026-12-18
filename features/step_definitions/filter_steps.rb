# frozen_string_literal: true

# Steps for issue #47: Filter care requests.

Given("these published posts exist:") do |table|
  owner = account_named("filter_owner")
  profile = owner.pet_owner_profile
  pet = profile.pets.first || FactoryBot.create(:pet, pet_owner_profile: profile, name: "Mowgli")
  place_map = Post::PLACE_LABELS.invert

  table.hashes.each do |row|
    place_key = place_map.fetch(row.fetch("place"))
    attrs = {
      pet_owner_profile: profile,
      pets: [ pet ],
      title: row.fetch("title"),
      visibility: "public",
      service_type: row.fetch("service").downcase,
      place: place_key,
      start_date: Date.parse(row.fetch("start")),
      end_date: Date.parse(row.fetch("end")),
      quoted_price: row.fetch("price"),
      price_unit: "total"
    }
    if place_key == "boarding_site"
      attrs[:place_name] = "Happy Paws"
      attrs[:place_address] = "123 Main St"
    end
    FactoryBot.create(:post, attrs)
  end
end

When("I filter by service {string}") do |service|
  within(".app-banner") do
    click_link "Browse"
  end
  select service, from: "Service"
  click_button "Apply filters"
end

When("I filter by dates {string} to {string} and max price {int}") do |start_date, end_date, max_price|
  within(".app-banner") do
    click_link "Browse"
  end
  fill_in "From", with: start_date
  fill_in "To", with: end_date
  fill_in "Max price", with: max_price.to_s
  click_button "Apply filters"
end
