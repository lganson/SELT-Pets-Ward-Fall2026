# frozen_string_literal: true

# Steps for issue #41, the owner reading what the sitter recorded and when.
# Reuses the booked post steps from task_completion_steps.rb (#40), "I am logged in as" (login_steps.rb)
# and "I should see {string}" (sign_up_steps.rb).

# The same setup as #40's two steps, in one sentence: the stay is "2026-12-20" to "2026-12-22".
# step runs another step from inside a step: https://cucumber.io/docs/cucumber/step-definitions/#calling-steps-from-step-definitions
Given("{string} has a booked post {string} with {string} as the sitter") do |owner_name, title, sitter_name|
  step %(#{owner_name.inspect} has a booked post #{title.inspect} from "2026-12-20" to "2026-12-22")
  step %(#{sitter_name.inspect} is the booked sitter)
end

# Creates the record straight in the database, as if the sitter had marked it done at that time.
# FactoryBot.create: https://github.com/thoughtbot/factory_bot/blob/main/GETTING_STARTED.md#using-factories
Given("{string} logged {string} at {string} with the note {string}") do |_sitter_name, task_name, time, note|
  FactoryBot.create(:task_execution, booking: @booking, care_task: @post.care_tasks.find_by!(name: task_name),
                    caretaker_profile: @sitter.caretaker_profile,
                    performed_at: Time.zone.parse(time), note: note)
end

# Issue #158: the same record, at a Central wall-clock time.
Given("{string} logged {string} at {string} Central time with the note {string}") do |_sitter_name, task_name, time, note|
  FactoryBot.create(:task_execution, booking: @booking, care_task: @post.care_tasks.find_by!(name: task_name),
                    caretaker_profile: @sitter.caretaker_profile,
                    performed_at: central_time(time), note: note)
end

# The owner (or sitter) clicks My Bookings in the banner, then the post, then View timeline (AGENTS.md rule 4).
When("I view the timeline for {string}") do |title|
  within(".app-banner") { click_link "My Bookings" }
  click_link title
  click_link "View timeline"
end

# A stranger has no link to the timeline, so they type its address, the way a URL is guessed.
# visit: https://rubydoc.info/github/teamcapybara/capybara/Capybara/Session#visit-instance_method
When("I visit the timeline for {string}") do |title|
  visit post_timeline_path(Post.find_by!(title: title))
end
