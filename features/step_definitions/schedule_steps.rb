# frozen_string_literal: true

# Steps for issue #28: see a post's day-by-day schedule.

Given("a published post from {string} to {string} with {string} {int} times per day and {string} {int} time per day for {int} minutes") do |start_date, end_date, task1_name, task1_times, task2_name, task2_times, task2_duration|
  owner = Account.find_by(email: "mowgli_mom@example.com") ||
          FactoryBot.create(:account, first_name: "Owner", email: "mowgli_mom@example.com", role_pet_owner: "1", role_caretaker: "0")
  pet = owner.pet_owner_profile.pets.first ||
        FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli")

  task1 = FactoryBot.create(:care_task,
                            pet: pet,
                            name: task1_name,
                            times_per_day: task1_times,
                            duration: nil)

  task2 = FactoryBot.create(:care_task,
                            pet: pet,
                            name: task2_name,
                            times_per_day: task2_times,
                            duration: task2_duration)

  @post = FactoryBot.create(:post,
                            pet_owner_profile: owner.pet_owner_profile,
                            pets: [ pet ],
                            care_tasks: [ task1, task2 ],
                            title: "Weekend care",
                            start_date: Date.parse(start_date),
                            end_date: Date.parse(end_date),
                            visibility: "public",
                            service_type: "sitting",
                            place: "owner_home")
end

Given("a published post with no care tasks") do
  owner = Account.find_by(email: "mowgli_mom@example.com") ||
          FactoryBot.create(:account, first_name: "Owner", email: "mowgli_mom@example.com", role_pet_owner: "1", role_caretaker: "0")
  pet = owner.pet_owner_profile.pets.first ||
        FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli")

  @post = FactoryBot.create(:post,
                            pet_owner_profile: owner.pet_owner_profile,
                            pets: [ pet ],
                            title: "Simple post",
                            start_date: Date.current + 1.day,
                            end_date: Date.current + 3.days,
                            visibility: "public",
                            service_type: "sitting",
                            place: "owner_home")
end

When("I view the post") do
  visit post_path(@post)
end

Then("I should see {int} day rows") do |count|
  expect(page).to have_css(".day-row", count: count)
end

Then("each day should show {string}") do |summary_text|
  day_rows = all(".day-row")
  expect(day_rows).not_to be_empty
  day_rows.each do |row|
    expect(row).to have_content(summary_text)
  end
end
