# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Post care tasks interactive JS", type: :system, js: true do
  # The driver comes from the js: true hook in rails_helper.
  before do
    next if self.class.chrome_available?
    raise "Headless Chrome could not start" if ENV["REQUIRE_CHROME"]

    skip "Headless Chrome is not available on this machine"
  end

  # Starts Chrome once per run. Skips locally wherever no browser can start; CI sets REQUIRE_CHROME to fail instead.
  # --no-sandbox because CI runs as root.
  def self.chrome_available?
    return @chrome_available if defined?(@chrome_available)

    options = Selenium::WebDriver::Chrome::Options.new(args: %w[--headless=new --no-sandbox --disable-dev-shm-usage])
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"]
    Selenium::WebDriver.for(:chrome, options: options).quit
    @chrome_available = true
  rescue Selenium::WebDriver::Error::WebDriverError
    @chrome_available = false
  end

  let(:owner_account) { create(:account) }
  let(:owner_profile) { owner_account.pet_owner_profile }
  let!(:mowgli) { create(:pet, pet_owner_profile: owner_profile, name: "Mowgli") }
  let!(:baloo) { create(:pet, pet_owner_profile: owner_profile, name: "Baloo") }
  let!(:mowgli_task) { create(:care_task, pet: mowgli, name: "Mowgli Walk", times_per_day: 1) }
  let!(:baloo_task) { create(:care_task, pet: baloo, name: "Baloo Honey", times_per_day: 1) }

  before do
    visit login_path
    fill_in "Email", with: owner_account.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
  end

  it "dynamically updates dropdown options and removes tasks when checking/unchecking pets on /posts/new" do
    visit new_post_path

    # Initially no pets selected, so saved tasks select is hidden or has no pet options
    expect(page).not_to have_select("saved_care_task_id")

    # Check Mowgli -> Mowgli's care task appears in dropdown
    check "Mowgli"
    expect(page).to have_select("saved_care_task_id")
    within("#saved_care_task_id") do
      expect(page).to have_content("Mowgli Walk")
      expect(page).not_to have_content("Baloo Honey")
    end

    # Add Mowgli's task to the post
    select mowgli_task.display_with_details, from: "saved_care_task_id"
    click_button "Add to Post"
    within("#care-tasks-list") do
      expect(page).to have_content("Mowgli Walk")
    end

    # Check Baloo -> Baloo's care task is added to dropdown alongside Mowgli's
    check "Baloo"
    within("#saved_care_task_id") do
      expect(page).to have_content("Mowgli Walk")
      expect(page).to have_content("Baloo Honey")
    end

    # Uncheck Mowgli -> Mowgli's task disappears from dropdown AND is removed from selected tasks list
    uncheck "Mowgli"
    within("#saved_care_task_id") do
      expect(page).not_to have_content("Mowgli Walk")
      expect(page).to have_content("Baloo Honey")
    end
    within("#care-tasks-list") do
      expect(page).not_to have_content("Mowgli Walk")
    end
    expect(page).to have_content("No care tasks added yet.")
  end

  it "removes inline-created care tasks when unchecking a pet on /posts/new after Turbo navigation" do
    visit posts_path
    click_link "New post"

    check "Mowgli"
    fill_in "post[new_care_task][name]", with: "Mowgli Brush"
    click_button "Add Care Task"

    within("#care-tasks-list") do
      expect(page).to have_content("Mowgli Brush")
    end

    uncheck "Mowgli"
    within("#care-tasks-list") do
      expect(page).not_to have_content("Mowgli Brush")
    end
    expect(page).to have_content("No care tasks added yet.")
  end

  it "dynamically updates dropdown options and hides/restores tasks when checking/unchecking pets on /posts/:id/edit" do
    mowgli_second_task = create(:care_task, pet: mowgli, name: "Mowgli Vet", times_per_day: 1)
    existing_post = create(:post, title: "Edit Test Post", pet_owner_profile: owner_profile, pets: [ mowgli ])
    existing_post.care_tasks << mowgli_task

    visit edit_post_path(existing_post)

    # Initially Mowgli is checked (with Mowgli Walk selected); Baloo is unchecked and Baloo Honey is not shown
    within("#post-care-tasks-list") do
      expect(page).to have_content("Mowgli Walk")
    end
    within("#care_task_id") do
      expect(page).to have_content(mowgli_second_task.name)
      expect(page).not_to have_content("Mowgli Walk")
    end
    expect(page).not_to have_content("Baloo Honey")

    # Check Baloo -> Baloo Honey appears in the saved care tasks dropdown
    check "Baloo"
    expect(page).to have_select("care_task_id")
    within("#care_task_id") do
      expect(page).to have_content("Baloo Honey")
    end

    # Add Baloo Honey to post while Baloo is checked
    select baloo_task.display_with_details, from: "care_task_id"
    click_button "Add to Post"

    expect(page).to have_content("Task added to post")
    expect(page).to have_checked_field("Baloo")
    within("#post-care-tasks-list") do
      expect(page).to have_content("Mowgli Walk")
      expect(page).to have_content("Baloo Honey")
    end

    # Uncheck Mowgli -> Mowgli Walk is hidden from selected tasks list and Mowgli Vet disappears from dropdown
    uncheck "Mowgli"
    within("#post-care-tasks-list") do
      expect(page).not_to have_content("Mowgli Walk")
      expect(page).to have_content("Baloo Honey")
    end
    expect(page).not_to have_select("care_task_id")

    # Uncheck Baloo -> Baloo Honey is hidden from selected tasks list and empty notice appears
    uncheck "Baloo"
    within("#post-care-tasks-list") do
      expect(page).not_to have_content("Baloo Honey")
    end
    expect(page).to have_content("No care tasks added yet.")

    # Check Mowgli back -> Mowgli Walk returns to selected list and Mowgli Vet (not Mowgli Walk) appears in dropdown
    check "Mowgli"
    within("#post-care-tasks-list") do
      expect(page).to have_content("Mowgli Walk")
      expect(page).not_to have_content("Baloo Honey")
    end
    expect(page).to have_select("care_task_id")
    within("#care_task_id") do
      expect(page).to have_content("Mowgli Vet")
      expect(page).not_to have_content("Mowgli Walk")
      expect(page).not_to have_content("Baloo Honey")
    end
  end

  it "does not persist removed pet care tasks on /posts/new when unchecking a pet before creating" do
    visit new_post_path
    fill_in "Title", with: "Selective Pet Post"
    select "Sitting", from: "Service type"
    select "Owner's home", from: "Place"
    fill_in "Start date", with: Date.current + 5
    fill_in "End date", with: Date.current + 7

    check "Mowgli"
    check "Baloo"
    select baloo_task.display_with_details, from: "saved_care_task_id"
    click_button "Add to Post"
    within("#care-tasks-list") { expect(page).to have_content("Baloo Honey") }

    select "Baloo", from: "post[new_care_task][pet_id]"
    fill_in "post[new_care_task][name]", with: "Baloo Swim"
    click_button "Add Care Task"
    within("#care-tasks-list") { expect(page).to have_content("Baloo Swim") }

    select mowgli_task.display_with_details, from: "saved_care_task_id"
    click_button "Add to Post"

    uncheck "Baloo"
    click_button "Create Post"

    expect(page).to have_content("Post created")
    created_post = Post.find_by!(title: "Selective Pet Post")
    visit post_path(created_post)
    within("#post-care-tasks-list") do
      expect(page).to have_content("Mowgli Walk")
      expect(page).not_to have_content("Baloo Honey")
      expect(page).not_to have_content("Baloo Swim")
    end
  end

  it "removes unchecked pet's care tasks from the post when updating on /posts/:id/edit" do
    existing_post = create(:post, title: "Multi Pet Post", pet_owner_profile: owner_profile, pets: [ mowgli, baloo ])
    existing_post.care_tasks << [ mowgli_task, baloo_task ]

    visit edit_post_path(existing_post)
    uncheck "Baloo"
    within("#post-care-tasks-list") { expect(page).not_to have_content("Baloo Honey") }

    click_button "Update Post"
    expect(page).to have_content("Post updated")

    visit post_path(existing_post)
    expect(page).to have_content("Mowgli")
    expect(page).not_to have_content("Baloo")
    within("#post-care-tasks-list") do
      expect(page).to have_content("Mowgli Walk")
      expect(page).not_to have_content("Baloo Honey")
    end
  end

  it "keeps DOM and post care tasks consistent if a pet is unchecked and re-checked or another task is removed on /posts/:id/edit" do
    existing_post = create(:post, title: "Sync Check Post", pet_owner_profile: owner_profile, pets: [ mowgli, baloo ])
    existing_post.care_tasks << [ mowgli_task, baloo_task ]

    visit edit_post_path(existing_post)

    # Uncheck Baloo then re-check Baloo without leaving page
    uncheck "Baloo"
    within("#post-care-tasks-list") { expect(page).not_to have_content("Baloo Honey") }

    check "Baloo"
    within("#post-care-tasks-list") do
      expect(page).to have_content("Baloo Honey")
    end
    expect(page).not_to have_select("care_task_id")

    # Uncheck Baloo and click Remove on Mowgli Walk -> Baloo should stay removed on reload
    uncheck "Baloo"
    within("#post-care-tasks-list") do
      task_item = find("li", text: "Mowgli Walk")
      within(task_item) { click_button "Remove" }
    end

    expect(page).to have_content("Task removed from post")
    expect(page).not_to have_checked_field("Baloo")
    expect(existing_post.reload.care_tasks).to be_empty
  end

  it "renders reusable care task cards in side-by-side layout across new post, post show, posts index, and pet profile" do
    visit new_post_path
    expect(page).to have_css(".two-column-layout")

    fill_in "Title", with: "Card Layout Post"
    select "Sitting", from: "Service type"
    select "Owner's home", from: "Place"
    fill_in "Start date", with: Date.current + 5
    fill_in "End date", with: Date.current + 7

    check "Mowgli"
    select mowgli_task.display_with_details, from: "saved_care_task_id"
    click_button "Add to Post"

    within("#care-tasks-list") do
      expect(page).to have_css(".care-task-card", text: "Mowgli Walk")
      expect(page).to have_css(".care-task-card__footer .care-task-card__pet-badge", exact_text: "Mowgli")
    end

    click_button "Create Post"
    expect(page).to have_content("Post created")
    expect(page).to have_css(".care-task-card--compact .care-task-card__footer .care-task-card__pet-badge", exact_text: "Mowgli")

    created_post = Post.find_by!(title: "Card Layout Post")
    visit post_path(created_post)
    expect(page).to have_css(".two-column-layout")
    within("#post-care-tasks-list") do
      expect(page).to have_css(".care-task-card", text: "Mowgli Walk")
      expect(page).to have_css(".care-task-card__footer .care-task-card__pet-badge", exact_text: "Mowgli")
    end

    visit pet_path(mowgli)
    expect(page).to have_css(".two-column-layout")
    within("#pet-care-tasks-list") do
      expect(page).to have_css(".care-task-card", text: "Mowgli Walk")
      expect(page).to have_css(".care-task-card__footer .care-task-card__pet-badge", exact_text: "Mowgli")
    end
  end

  it "preserves double quotes and multi-line notes in the JS care task builder without truncation" do
    visit new_post_path
    fill_in "Title", with: "Quoted Notes Post"
    select "Sitting", from: "Service type"
    select "Owner's home", from: "Place"
    fill_in "Start date", with: Date.current + 5
    fill_in "End date", with: Date.current + 7

    check "Mowgli"
    fill_in "post[new_care_task][name]", with: 'Walk on 6" leash'
    fill_in "post[new_care_task][notes]", with: "Use 1/2 \"cup\" kibble\nCheck \"water\" bowl"
    click_button "Add Care Task"

    within("#care-tasks-list") do
      expect(page).to have_content('Walk on 6" leash x 1/day')
      expect(page).to have_content('Use 1/2 "cup" kibble')
      expect(page).to have_content('Check "water" bowl')
    end

    click_button "Create Post"
    expect(page).to have_content("Post created")

    created_task = mowgli.care_tasks.find_by!(name: 'Walk on 6" leash')
    expect(created_task.notes).to eq("Use 1/2 \"cup\" kibble\nCheck \"water\" bowl")
  end

  it "rejects zero or negative numeric inputs in the JS care task builder before appending" do
    visit new_post_path
    check "Mowgli"
    fill_in "post[new_care_task][name]", with: "Invalid Times"
    fill_in "post[new_care_task][times_per_day]", with: "0"

    alert_text = accept_alert do
      click_button "Add Care Task"
    end
    expect(alert_text).to include("Times per day must be at least 1")
    expect(page).not_to have_css("#care-tasks-list li")

    fill_in "post[new_care_task][times_per_day]", with: "1"
    fill_in "post[new_care_task][duration]", with: "-5"
    duration_alert = accept_alert do
      click_button "Add Care Task"
    end
    expect(duration_alert).to include("Duration must be greater than 0")
    expect(page).not_to have_css("#care-tasks-list li")
  end

  it "preserves added care tasks in #care-tasks-list across 422 validation errors on /posts/new" do
    visit new_post_path
    check "Mowgli"
    select mowgli_task.display_with_details, from: "saved_care_task_id"
    click_button "Add to Post"

    fill_in "post[new_care_task][name]", with: "Evening Brush"
    click_button "Add Care Task"

    click_button "Create Post"
    expect(page).to have_content("Title can't be blank")
    within("#care-tasks-list") do
      expect(page).to have_content("Mowgli Walk")
      expect(page).to have_content("Evening Brush")
    end

    fill_in "Title", with: "Recovered Post"
    select "Sitting", from: "Service type"
    select "Owner's home", from: "Place"
    fill_in "Start date", with: Date.current + 5
    fill_in "End date", with: Date.current + 7
    click_button "Create Post"

    expect(page).to have_content("Post created")
    created_post = Post.find_by!(title: "Recovered Post")
    expect(created_post.care_tasks.pluck(:name)).to match_array([ "Mowgli Walk", "Evening Brush" ])
  end

  it "preserves zero checked pets when Add Care Task fails with 422 on /posts/:id/edit" do
    existing_post = create(:post, title: "Zero Pet Edit Post", pet_owner_profile: owner_profile, pets: [ mowgli ])

    visit edit_post_path(existing_post)
    uncheck "Mowgli"
    expect(page).to have_select("care_task[pet_id]", options: [ "-- Select a pet above first --" ])

    within(".new-care-task-section") do
      fill_in "Task Name", with: "No Pet Task"
      click_button "Add Care Task"
    end

    expect(page).to have_content("Please select a pet")
    expect(page).not_to have_checked_field("Mowgli")
    expect(page).not_to have_checked_field("Baloo")
    expect(page).to have_select("care_task[pet_id]", options: [ "-- Select a pet above first --" ])
  end

  it "restores pet options after navigating away from /posts/new and returning via browser back" do
    visit new_post_path
    expect(page).to have_select("post[new_care_task][pet_id]", options: [ "-- Select a pet above first --" ])

    click_link "Cancel and return to My Posts"
    expect(page).to have_content("My Posts")

    page.go_back
    expect(page).to have_content("New Post")
    check "Mowgli"
    expect(page).to have_select("post[new_care_task][pet_id]", with_options: [ "Mowgli" ])
    expect(page).to have_select("saved_care_task_id", with_options: [ mowgli_task.display_with_details ])
  end
end
