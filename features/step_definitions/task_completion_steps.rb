# frozen_string_literal: true

# Steps for issue #40, the booked sitter recording care tasks as they do them.
# Reuses account_named and published_post_for (make_offer_steps.rb) and log_in_as (login_steps.rb).

# Set up the day before the stay starts, so "start can't be in the past" holds on any real date.
Given("{string} has a booked post {string} from {string} to {string}") do |name, title, start_date, end_date|
  travel_to(Date.parse(start_date) - 1) do
    @post = published_post_for(account_named(name), title)
    @post.update!(start_date: Date.parse(start_date), end_date: Date.parse(end_date))
  end
end

Given("it has the task {string} {int} times per day") do |name, times|
  @care_task = FactoryBot.create(:care_task, name: name, times_per_day: times, pet: @post.pets.first)
  @post.care_tasks << @care_task
end

# Booking.accept! is how the owner books a sitter (accept_offer_steps.rb).
Given("{string} is the booked sitter") do |name|
  @sitter = account_named(name, owner: false, sitter: true)
  offer = FactoryBot.create(:offer, post: @post, caretaker_profile: @sitter.caretaker_profile)
  @booking = Booking.accept!(offer)
end

Given("the time is {string}") do |time|
  travel_to Time.zone.parse(time)
end

Given("I have logged {string} {int} times today") do |_name, count|
  FactoryBot.create_list(:task_execution, count, booking: @booking, care_task: @care_task,
                                                 caretaker_profile: @sitter.caretaker_profile)
end

# The sitter opens the post from My Bookings in the banner (AGENTS.md rule 4).
def mark_done(task_name, note: nil)
  within(".app-banner") { click_link "My Bookings" }
  click_link @post.title
  within(:xpath, "//li[contains(@class, 'care-task-card')][.//*[contains(., '#{task_name}')]]") do
    fill_in "Note", with: note if note
    click_button "Mark done"
  end
end

When("I mark {string} as done with the note {string}") do |task_name, note|
  mark_done(task_name, note: note)
end

When("I try to mark {string} as done") do |task_name|
  mark_done(task_name)
end

Then("the record should show the time {string} and the note {string}") do |time, note|
  within("#task-executions-#{@care_task.id}") do
    expect(page).to have_content(time)
    expect(page).to have_content(note)
  end
end
