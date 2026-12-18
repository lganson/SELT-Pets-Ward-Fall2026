# frozen_string_literal: true

Given("{string} has a care task {string}") do |pet_name, task_name|
  pet = Pet.find_by!(name: pet_name)
  FactoryBot.create(:care_task, pet: pet, name: task_name, times_per_day: 2)
end

Given("I have a post titled {string} for {string}") do |title, pet_name|
  pet = Pet.find_by!(name: pet_name)
  @post = FactoryBot.create(:post, title: title, pet_owner_profile: @logged_in_account.pet_owner_profile, pets: [ pet ])
end

Given("I have a post titled {string} for {string} and {string}") do |title, pet1_name, pet2_name|
  pet1 = Pet.find_by!(name: pet1_name)
  pet2 = Pet.find_by!(name: pet2_name)
  @post = FactoryBot.create(:post, title: title, pet_owner_profile: @logged_in_account.pet_owner_profile, pets: [ pet1, pet2 ])
end

When("I visit the page for pet {string}") do |pet_name|
  click_link "My Pets"
  click_link pet_name
end

When("I add a care task {string} with {int} times per day, {int} minutes, and notes {string}") do |name, times, duration, notes|
  within("#pet-care-tasks-section") do
    fill_in "Task", with: name
    fill_in "Times per day", with: times
    fill_in "Duration (minutes)", with: duration
    fill_in "Notes", with: notes
    click_button "Add Care Task"
  end
end

When("I add a care task {string} on days {string} with {int} times per day, {int} minutes, and notes {string}") do |name, days_str, times, duration, notes|
  within("#pet-care-tasks-section") do
    fill_in "Task", with: name
    fill_in "Times per day", with: times
    fill_in "Duration (minutes)", with: duration
    fill_in "Notes", with: notes
    days_str.split(",").map(&:strip).each do |day|
      check day
    end
    click_button "Add Care Task"
  end
end

When("I add a care task {string} with {int} times per day") do |name, times|
  within("#pet-care-tasks-section") do
    fill_in "Task", with: name
    fill_in "Times per day", with: times
    click_button "Add Care Task"
  end
end

When("I add a care task {string} with {int} times per day and {int} minutes") do |name, times, duration|
  within("#pet-care-tasks-section") do
    fill_in "Task", with: name
    fill_in "Times per day", with: times
    fill_in "Duration (minutes)", with: duration
    click_button "Add Care Task"
  end
end

Then("I should see {string} under Care Tasks") do |content|
  within("#pet-care-tasks-section") do
    expect(page).to have_content(content)
  end
end

Then("I should not see {string}") do |text|
  expect(page).not_to have_content(text)
end

def fill_required_post_fields
  fill_in "Start date", with: Date.current + 7
  fill_in "End date", with: Date.current + 9
  select "Sitting", from: "Service type"
  select "Owner's home", from: "Place"
end

When("I draft a post titled {string} for {string} with saved care task {string}") do |title, pet_name, task_name|
  click_link "My Posts"
  click_link "New post"
  fill_in "Title", with: title
  check pet_name
  fill_required_post_fields
  select_elem = find("#saved_care_task_id")
  option_to_select = select_elem.all("option").find { |opt| opt.text.include?(task_name) }
  select_elem.select(option_to_select.text)
  click_button "Create Post"
end

When("I draft a post titled {string} for {string} with inline care task {string} with {int} times per day, {int} minutes, and notes {string}") do |title, pet_name, task_name, times, duration, notes|
  pet = Pet.find_by!(name: pet_name)
  click_link "My Posts"
  click_link "New post"
  fill_in "Title", with: title
  check pet_name
  fill_required_post_fields
  select pet.name, from: "post[new_care_task][pet_id]"
  fill_in "post[new_care_task][name]", with: task_name
  fill_in "post[new_care_task][times_per_day]", with: times
  fill_in "post[new_care_task][duration]", with: duration
  fill_in "post[new_care_task][notes]", with: notes
  click_button "Create Post"
end

When("I visit the post {string}") do |title|
  click_link "My Posts"
  click_link title
end

When("I open the edit page for post {string}") do |title|
  click_link "My Posts"
  click_link title
  click_link "Edit post"
end

Then("I should see {string} under Care Routine") do |content|
  within(".care-tasks-section") do
    expect(page).to have_content(content)
  end
end

When("I add the saved care task {string} to the post") do |task_name|
  within(".saved-care-tasks-section") do
    select_elem = find("select[name='care_task_id']")
    option_to_select = select_elem.all("option").find { |opt| opt.text.include?(task_name) }
    select_elem.select(option_to_select.text)
    click_button "Add to Post"
  end
end

Then("I should see {string} under Post Care Routine") do |content|
  within("#post-care-tasks-card") do
    expect(page).to have_content(content)
  end
end

When("I remove the care task {string} from the post") do |task_name|
  within("#post-care-tasks-list") do
    task_item = find("li", text: task_name)
    within(task_item) do
      click_button "Remove"
    end
  end
end

When("I click {string} for care task {string}") do |action_text, task_name|
  list_selector = page.has_css?("#post-care-tasks-list") ? "#post-care-tasks-list" : "#pet-care-tasks-list"
  within(list_selector) do
    task_item = find("li", text: task_name)
    within(task_item) do
      click_on action_text # a link on the pet page, a button on Edit Post (issue #99)
    end
  end
end

When("I update the care task name to {string} with {int} times per day, {int} minutes, and notes {string}") do |name, times, duration, notes|
  fill_in "Task", with: name
  fill_in "Times per day", with: times
  fill_in "Duration (minutes)", with: duration
  fill_in "Notes", with: notes
  click_button "Update Care Task"
end

When("I add a pet named {string} with species {string} and care task {string} with {int} times per day, {int} minutes, and notes {string}") do |pet_name, species, task_name, times, duration, notes|
  click_link "My Pets"
  click_link "Add a pet"
  fill_in "Name", with: pet_name
  fill_in "Species", with: species
  fill_in "new_pet_care_task_name", with: task_name
  fill_in "new_pet_care_task_times", with: times
  fill_in "new_pet_care_task_duration", with: duration
  fill_in "new_pet_care_task_notes", with: notes
  click_button "Add pet"
end

When("I uncheck pet {string}") do |pet_name|
  uncheck pet_name
end

When("I update the post") do
  click_button "Update Post"
end

Then("the care task form on the pet page should preserve days {string}, {int} times per day, {int} minutes, and notes {string}") do |days_str, times, duration, notes|
  within("#pet-care-tasks-section") do
    expect(find_field("Times per day").value).to eq(times.to_s)
    expect(find_field("Duration (minutes)").value).to eq(duration.to_s)
    expect(find_field("Notes").value).to eq(notes)
    days_str.split(",").map(&:strip).each do |day|
      expect(page).to have_checked_field(day)
    end
  end
end
