# frozen_string_literal: true

# Steps for issue #115: sitter schedule calendar.

Given("I have accepted bookings for {string} from {string} to {string} and {string} from {string} to {string}") do |title1, start1, end1, title2, start2, end2|
  owner = Account.find_by(email: "owner_schedule@example.com") ||
          FactoryBot.create(:account, first_name: "Owner", email: "owner_schedule@example.com", role_pet_owner: "1", role_caretaker: "0")
  pet = owner.pet_owner_profile.pets.first ||
        FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli")

  post1 = FactoryBot.create(:post,
                            pet_owner_profile: owner.pet_owner_profile,
                            pets: [ pet ],
                            title: title1,
                            start_date: Date.parse(start1),
                            end_date: Date.parse(end1),
                            visibility: "public")
  offer1 = FactoryBot.create(:offer, post: post1, caretaker_profile: @logged_in_account.caretaker_profile)
  Booking.accept!(offer1)

  post2 = FactoryBot.create(:post,
                            pet_owner_profile: owner.pet_owner_profile,
                            pets: [ pet ],
                            title: title2,
                            start_date: Date.parse(start2),
                            end_date: Date.parse(end2),
                            visibility: "public")
  offer2 = FactoryBot.create(:offer, post: post2, caretaker_profile: @logged_in_account.caretaker_profile)
  Booking.accept!(offer2)
end

Given("I have no accepted bookings") do
  expect(@logged_in_account.caretaker_profile.booked_posts).to be_empty
end

When("I view my sitter schedule") do
  # AGENTS.md rule 4: click link like a real user
  click_link "My Schedule"
end

Then("I should see my care calendar") do
  expect(page).to have_css(".schedule-calendar-card")
end

Then("{string} should show scheduled visits for both {string} and {string}") do |date_str, post1, post2|
  target_date = Date.parse(date_str)
  day_card = find(".calendar-day-card[data-date='#{target_date}']")
  expect(day_card).to have_content(post1)
  expect(day_card).to have_content(post2)
end
