# frozen_string_literal: true

require "rails_helper"

# Request specs for editing and deleting posts (issue #18).
# HTTP status(s): https://github.com/rspec/rspec-rails#request-specs
RSpec.describe "Posts", type: :request do
  let(:owner) { create(:account) }
  let(:other_account) { create(:account) }
  let(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile) }
  let!(:owner_post) do
    create(:post, title: "Weekend care", pet_owner_profile: owner.pet_owner_profile, pets: [ pet ])
  end

  it "owner can update a post" do
    log_in_as(owner)

    patch post_path(owner_post), params: { post: { title: "Long weekend care" } }

    expect(response).to redirect_to(posts_path)
    expect(owner_post.reload.title).to eq("Long weekend care")
  end

  it "non-owner cannot update or destroy a post" do
    log_in_as(other_account)

    patch post_path(owner_post), params: { post: { title: "Hacked title" } }

    expect(response).to have_http_status(:not_found)
    expect(owner_post.reload.title).to eq("Weekend care")
    expect { delete post_path(owner_post) }.not_to change(Post, :count)
    expect(response).to have_http_status(:not_found)
  end
  it "owner can delete a post" do
    log_in_as(owner)

    expect {
      delete post_path(owner_post)
    }.to change(Post, :count).by(-1)

    expect(response).to redirect_to(posts_path)
    expect(response).to have_http_status(:see_other)
  end

  # Chris's review on !59: a booked post keeps its booking.
  it "won't delete a booked post" do
    log_in_as(owner)
    owner_post.update!(visibility: "public")
    Booking.accept!(create(:offer, post: owner_post))

    get post_path(owner_post)
    expect(response.body).to include("This post is booked, so it can't be deleted")
    expect(response.body).not_to include("Delete post")

    expect { delete post_path(owner_post) }.not_to change(Post, :count)
    expect(response).to redirect_to(post_path(owner_post))
    expect(response).to have_http_status(:see_other)
    follow_redirect!
    expect(response.body).to include("A booked post can&#39;t be deleted")
  end

  it "renders edit on invalid update" do
    log_in_as(owner)

    patch post_path(owner_post), params: { post: { title: "" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(owner_post.reload.title).to eq("Weekend care") # Weekend care is the default in spec
  end

  describe "POST /posts with pet care tasks" do
    let!(:task1) { create(:care_task, pet: pet, name: "Morning Feed", times_per_day: 1) }
    let!(:task2) { create(:care_task, pet: pet, name: "Daily Walk", times_per_day: 1, duration: 30) }
    let(:base_post_params) do
      {
        pet_ids: [ pet.id ],
        start_date: Date.current + 5,
        end_date: Date.current + 7,
        service_type: "sitting",
        place: "owner_home"
      }
    end

    before { log_in_as(owner) }

    it "creates a post linking existing pet care tasks via care_task_ids" do
      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Holiday Care",
            care_task_ids: [ task1.id, task2.id ]
          )
        }
      }.to change(Post, :count).by(1).and change(PostCareTask, :count).by(2)

      expect(response).to redirect_to(posts_path)
      created_post = Post.find_by(title: "Holiday Care")
      expect(created_post.care_tasks).to match_array([ task1, task2 ])
    end

    it "associates a previously saved care task via saved_care_task_picker parameter" do
      saved_task = FactoryBot.create(:care_task, pet: pet, name: "Brush")

      expect {
        post posts_path, params: {
          post: base_post_params.merge(title: "Trip with Picker Task"),
          saved_care_task_picker: saved_task.id
        }
      }.to change(Post, :count).by(1)
       .and change(PostCareTask, :count).by(1)

      created_post = Post.find_by(title: "Trip with Picker Task")
      expect(created_post.care_tasks).to include(saved_task)
    end

    it "creates a post and defines a new care task for the pet inline" do
      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Trip with New Task",
            new_care_task: {
              pet_id: pet.id,
              name: "Brush Coat",
              times_per_day: 1,
              duration: 15,
              notes: "Use soft brush"
            }
          )
        }
      }.to change(Post, :count).by(1)
       .and change(CareTask, :count).by(1)
       .and change(PostCareTask, :count).by(1)

      expect(response).to redirect_to(posts_path)
      created_post = Post.find_by(title: "Trip with New Task")
      new_task = created_post.care_tasks.find_by(name: "Brush Coat")
      expect(new_task).to be_present
      expect(new_task.duration).to eq(15)
      expect(new_task.pet).to eq(pet)
    end

    it "creates a post and defines multiple new care tasks for the pet inline" do
      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Trip with Multiple Tasks",
            new_care_tasks: [
              {
                pet_id: pet.id,
                name: "Evening Play",
                times_per_day: 1,
                duration: 20
              },
              {
                pet_id: pet.id,
                name: "Night Medication",
                times_per_day: 1,
                notes: "With dinner"
              }
            ]
          )
        }
      }.to change(Post, :count).by(1)
       .and change(CareTask, :count).by(2)
       .and change(PostCareTask, :count).by(2)

      expect(response).to redirect_to(posts_path)
      created_post = Post.find_by(title: "Trip with Multiple Tasks")
      expect(created_post.care_tasks.count).to eq(2)
    end

    it "ignores care tasks belonging to pets that are not selected in pet_ids" do
      other_owner_pet = FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Baloo")
      other_pet_task = FactoryBot.create(:care_task, pet: other_owner_pet, name: "Baloo Honey")
      selected_pet_task = FactoryBot.create(:care_task, pet: pet, name: "Mowgli Walk")

      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Mowgli Only Trip",
            care_task_ids: [ selected_pet_task.id, other_pet_task.id ]
          ),
          saved_care_task_picker: other_pet_task.id
        }
      }.to change(Post, :count).by(1)
       .and change(PostCareTask, :count).by(1)

      created_post = Post.find_by(title: "Mowgli Only Trip")
      expect(created_post.care_tasks).to eq([ selected_pet_task ])
      expect(created_post.care_tasks).not_to include(other_pet_task)
    end

    it "creates a post and defines a weekly care task with days_of_week for the pet inline" do
      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Weekend Trip with Weekly Routine",
            new_care_task: {
              pet_id: pet.id,
              name: "Water Plants",
              times_per_day: 1,
              days_of_week: %w[Sat Sun],
              notes: "Ferns on patio"
            }
          )
        }
      }.to change(Post, :count).by(1)
       .and change(CareTask, :count).by(1)
       .and change(PostCareTask, :count).by(1)

      expect(response).to redirect_to(posts_path)
      created_post = Post.find_by(title: "Weekend Trip with Weekly Routine")
      weekly_task = created_post.care_tasks.find_by(name: "Water Plants")
      expect(weekly_task).to be_present
      expect(weekly_task.days_of_week).to eq(%w[Sat Sun])
      expect(weekly_task.summary).to eq("Water Plants x 2/week on Sat, Sun")
    end

    it "does not create orphaned inline care tasks when post validation fails and preserves submitted tasks" do
      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "",
            care_task_ids: [ task1.id ],
            new_care_task: {
              pet_id: pet.id,
              name: "Single Inline Task",
              times_per_day: 2,
              duration: 15,
              notes: "Fresh water"
            },
            new_care_tasks: [
              {
                pet_id: pet.id,
                name: "List Inline Task",
                times_per_day: 1,
                duration: 20,
                notes: "Keep leash ready",
                days_of_week: %w[Mon Fri]
              }
            ]
          )
        }
      }.to change(Post, :count).by(0)
       .and change(CareTask, :count).by(0)
       .and change(PostCareTask, :count).by(0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Morning Feed")
      expect(response.body).to include("List Inline Task")
      expect(response.body).to include("Single Inline Task")
      expect(response.body).to include('name="post[care_task_ids][]"')
      expect(response.body).to include('name="post[new_care_tasks][][name]"')
    end

    it "rejects invalid new_care_task with 422 and surfaces CareTask validation errors" do
      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Invalid Inline Single",
            new_care_task: {
              pet_id: pet.id,
              name: "Bad Walk",
              times_per_day: 0,
              duration: -5,
              days_of_week: %w[Funday]
            }
          )
        }
      }.to change(Post, :count).by(0).and change(CareTask, :count).by(0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Times per day must be at least 1")
      expect(response.body).to include("Duration must be greater than 0")
      expect(response.body).to include("Days of week contains invalid days: Funday")
    end

    it "rolls back valid inline tasks in new_care_tasks when another inline task is invalid" do
      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Partially Invalid List",
            new_care_tasks: [
              { pet_id: pet.id, name: "Valid First Task", times_per_day: 1 },
              { pet_id: pet.id, name: "Invalid Second Task", times_per_day: 0 }
            ]
          )
        }
      }.to change(Post, :count).by(0)
       .and change(CareTask, :count).by(0)
       .and change(PostCareTask, :count).by(0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Times per day must be at least 1")
      expect(response.body).to include("Valid First Task")
      expect(response.body).to include("Invalid Second Task")
    end

    it "does not overwrite an existing saved care task when an inline task shares its name" do
      original_notes = task1.notes

      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Duplicate Name Trip",
            new_care_task: {
              pet_id: pet.id,
              name: "Morning Feed",
              times_per_day: 5,
              notes: "Overwritten notes"
            }
          )
        }
      }.to change(Post, :count).by(0).and change(CareTask, :count).by(0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name has already been added for this pet")
      expect(task1.reload.times_per_day).to eq(1)
      expect(task1.notes).to eq(original_notes)
    end

    it "ignores missing and foreign care_task_ids without raising RecordNotFound" do
      foreign_pet = create(:pet, pet_owner_profile: other_account.pet_owner_profile, name: "Shere Khan")
      foreign_task = create(:care_task, pet: foreign_pet, name: "Roar")

      expect {
        post posts_path, params: {
          post: base_post_params.merge(
            title: "Filtered Task IDs",
            care_task_ids: [ task1.id, 999_999, foreign_task.id ]
          )
        }
      }.to change(Post, :count).by(1).and change(PostCareTask, :count).by(1)

      created = Post.find_by!(title: "Filtered Task IDs")
      expect(created.care_tasks).to eq([ task1 ])
    end

    it "always emits pet_id hidden fields for preserved inline tasks on 422 to prevent Rack field shifting" do
      post posts_path, params: {
        post: base_post_params.merge(
          title: "Mixed Inline Pets",
          new_care_tasks: [
            { pet_id: 999_999, name: "Orphan First Task", times_per_day: 1 },
            { pet_id: pet.id, name: "Valid Second Task", times_per_day: 1 }
          ]
        )
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body.scan('name="post[new_care_tasks][][pet_id]"').size).to eq(2)
    end
  end

  describe "GET /posts/:id/edit" do
    let(:post_record) { FactoryBot.create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ]) }
    let!(:other_owner_pet) { FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Baloo") }
    let!(:mowgli_task) { FactoryBot.create(:care_task, pet: pet, name: "Mowgli Walk") }
    let!(:baloo_task) { FactoryBot.create(:care_task, pet: other_owner_pet, name: "Baloo Honey") }

    before { log_in_as(owner) }

    it "only displays available care tasks and pet select options for selected pets in the post" do
      get edit_post_path(post_record)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Mowgli Walk")
      expect(response.body).not_to include("Baloo Honey")
    end
  end

  describe "PATCH /posts/:id" do
    let(:other_owner_pet) { FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Baloo") }
    let(:mowgli_task) { FactoryBot.create(:care_task, pet: pet, name: "Mowgli Walk") }
    let(:baloo_task) { FactoryBot.create(:care_task, pet: other_owner_pet, name: "Baloo Honey") }
    let!(:multi_post) do
      p = FactoryBot.create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet, other_owner_pet ])
      p.care_tasks << [ mowgli_task, baloo_task ]
      p
    end

    before { log_in_as(owner) }

    it "purges unselected pet's care tasks when a pet is unchecked from the post" do
      expect(multi_post.care_tasks.count).to eq(2)

      patch post_path(multi_post), params: {
        post: {
          title: "Mowgli Solo Care",
          pet_ids: [ pet.id ]
        }
      }

      expect(response).to redirect_to(posts_path)
      expect(multi_post.reload.pets).to eq([ pet ])
      expect(multi_post.care_tasks).to eq([ mowgli_task ])
      expect(CareTask.exists?(baloo_task.id)).to be(true)
    end

    it "keeps pet options scoped to checked pets when update validation fails" do
      mowgli_extra = FactoryBot.create(:care_task, pet: pet, name: "Mowgli Nap")
      baloo_extra = FactoryBot.create(:care_task, pet: other_owner_pet, name: "Baloo Swim")

      patch post_path(multi_post), params: {
        post: {
          title: "",
          pet_ids: [ pet.id ]
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(mowgli_extra.name)
      expect(response.body).not_to include(baloo_extra.name)
      expect(multi_post.reload.pets).to match_array([ pet, other_owner_pet ])
    end

    it "accepts new_care_tasks in params without raising UnknownAttributeError" do
      patch post_path(multi_post), params: {
        post: {
          title: "Updated With Ignored Inline Array",
          new_care_tasks: [ { pet_id: pet.id, name: "Ignored", times_per_day: 1 } ]
        }
      }

      expect(response).to redirect_to(posts_path)
      expect(multi_post.reload.title).to eq("Updated With Ignored Inline Array")
    end

    it "filters missing and foreign care_task_ids without raising RecordNotFound" do
      foreign_pet = create(:pet, pet_owner_profile: other_account.pet_owner_profile, name: "Shere Khan")
      foreign_task = create(:care_task, pet: foreign_pet, name: "Roar")

      patch post_path(multi_post), params: {
        post: {
          title: "Filtered Update",
          care_task_ids: [ mowgli_task.id, 999_999, foreign_task.id ]
        }
      }

      expect(response).to redirect_to(posts_path)
      expect(multi_post.reload.care_tasks).to eq([ mowgli_task ])
    end

    it "does not fall back to all owner pets in the add-task select when 0 pets are checked on 422" do
      patch post_path(multi_post), params: {
        post: {
          title: "Zero Pets Post",
          pet_ids: []
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("-- Select a pet above first --")
      expect(response.body).not_to include("<option value=\"#{pet.id}\">#{pet.name}</option>")
      expect(response.body).not_to include("<option value=\"#{other_owner_pet.id}\">#{other_owner_pet.name}</option>")
    end
  end

  describe "GET /posts/:id/available_care_tasks" do
    let!(:other_owner_pet) { FactoryBot.create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Baloo") }
    let!(:foreign_pet) { FactoryBot.create(:pet, pet_owner_profile: other_account.pet_owner_profile, name: "Shere Khan") }
    let!(:mowgli_task) { FactoryBot.create(:care_task, pet: pet, name: "Mowgli Walk") }
    let!(:baloo_task) { FactoryBot.create(:care_task, pet: other_owner_pet, name: "Baloo Honey") }
    let!(:foreign_task) { FactoryBot.create(:care_task, pet: foreign_pet, name: "Roar") }
    let!(:post_record) { FactoryBot.create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ]) }

    it "redirects unauthenticated users to login" do
      get available_care_tasks_post_path(post_record), params: { pet_ids: [ pet.id ] }

      expect(response).to redirect_to(login_path)
    end

    it "returns 404 when accessed by another owner" do
      log_in_as(other_account)

      get available_care_tasks_post_path(post_record), params: { pet_ids: [ pet.id ] }

      expect(response).to have_http_status(:not_found)
    end

    context "when logged in as the post owner" do
      before { log_in_as(owner) }

      it "returns JSON tasks and pets only for the specified owner's selected pet IDs" do
        get available_care_tasks_post_path(post_record), params: {
          pet_ids: [ pet.id, other_owner_pet.id, foreign_pet.id ],
          exclude_task_ids: [ mowgli_task.id ]
        }

        expect(response).to have_http_status(:ok)
        body = response.parsed_body
        expect(body["pets"].map { |p| p["id"] }).to match_array([ pet.id, other_owner_pet.id ])
        expect(body["tasks"].map { |t| t["id"] }).to eq([ baloo_task.id ])
        expect(body["tasks"].map { |t| t["id"] }).not_to include(mowgli_task.id, foreign_task.id)
      end

      it "defaults exclude_task_ids to post's attached care tasks when omitted" do
        post_record.care_tasks << mowgli_task

        get available_care_tasks_post_path(post_record), params: { pet_ids: [ pet.id, other_owner_pet.id ] }

        expect(response).to have_http_status(:ok)
        body = response.parsed_body
        expect(body["tasks"].map { |t| t["id"] }).to eq([ baloo_task.id ])
      end
    end
  end

  # Issue #19: the form's date fields reach the model.
  it "owner can create a post with a date range" do
    log_in_as(owner)
    start_date = Date.current + 5
    end_date = Date.current + 7

    post posts_path, params: {
      post: {
        title: "Vacation care", pet_ids: [ pet.id ], start_date: start_date, end_date: end_date,
        service_type: "walking", place: "boarding_site", place_name: "Happy Paws", place_address: "123 Main St"
      }
    }

    created = Post.find_by!(title: "Vacation care")
    expect(response).to redirect_to(posts_path)
    expect([ created.start_date, created.end_date ]).to eq([ start_date, end_date ])
    expect(created.service_type).to eq("walking") # issue #22
    expect(created.place_text).to eq("Happy Paws, 123 Main St") # issue #21
  end

  # Issue #37 (review on !31): the price fields are permitted and saved on create and update.
  describe "quoted price" do
    before { log_in_as(owner) }

    it "saves a quoted price on a new post" do
      post posts_path, params: {
        post: {
          title: "Priced care", pet_ids: [ pet.id ], start_date: Date.current + 5, end_date: Date.current + 7,
          service_type: "sitting", place: "owner_home", quoted_price: "40", price_unit: "per_day"
        }
      }

      created = Post.find_by!(title: "Priced care")
      expect(created).to have_attributes(quoted_price_cents: 4000, price_unit: "per_day")
    end

    it "saves a quoted price on an existing post" do
      patch post_path(owner_post), params: { post: { quoted_price: "120.50", price_unit: "total" } }

      expect(response).to redirect_to(posts_path)
      expect(owner_post.reload).to have_attributes(quoted_price_cents: 12_050, price_unit: "total")
    end

    it "starts the price unit blank on the form" do
      get new_post_path
      expect(response.body).to include('<option value="">Choose unit</option>')

      get edit_post_path(owner_post)
      expect(response.body).to include('<option value="">Choose unit</option>')
    end

    it "asks for a unit when a price is given without one" do
      patch post_path(owner_post), params: { post: { quoted_price: "40", price_unit: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Price unit can&#39;t be blank")
      expect(owner_post.reload.quoted_price_cents).to be_nil
    end
  end

  it "owner can change a post's dates" do
    log_in_as(owner)
    new_end = owner_post.end_date + 1

    patch post_path(owner_post), params: { post: { end_date: new_end } }

    expect(owner_post.reload.end_date).to eq(new_end)
  end

  it "owner can add instructions to a post" do
    log_in_as(owner)

    patch post_path(owner_post), params: { post: { instructions: "Spare key is under the mat" } }
    expect(response).to redirect_to(posts_path)
    expect(owner_post.reload.instructions).to eq("Spare key is under the mat")
  end

  it "rejects instructions over 2,000 characters" do
    log_in_as(owner)

    patch post_path(owner_post), params: { post: { instructions: "a" * 2001 } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(owner_post.reload.instructions).to be_nil
  end

  it "non-owner cannot add instructions to a post" do
    log_in_as(other_account)
    patch post_path(owner_post), params: { post: { instructions: "Not mine" } }
    expect(response).to have_http_status(:not_found)
    expect(owner_post.reload.instructions).to be_nil
  end

  describe "GET /posts/:id (Daily Schedule)" do
    let(:sitter) { create(:account, role_pet_owner: "0", role_caretaker: "1") }
    let(:scheduled_post) do
      create(:post,
             title: "Scheduled care",
             pet_owner_profile: owner.pet_owner_profile,
             pets: [ pet ],
             visibility: "public",
             start_date: Date.current + 7,
             end_date: Date.current + 9)
    end

    it "renders day rows and visit estimates when tasks are present" do
      feed = create(:care_task, pet: pet, name: "Feed", times_per_day: 2, duration: nil)
      walk = create(:care_task, pet: pet, name: "Walk", times_per_day: 1, duration: 30)
      scheduled_post.care_tasks << [ feed, walk ]

      log_in_as(sitter)
      get post_path(scheduled_post)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Daily Schedule")
      expect(response.body).to include("3 visits, about 30 min")
      expect(response.body).to include("Feed")
      expect(response.body).to include("Walk")
    end

    it "shows empty schedule message when no tasks are present" do
      log_in_as(sitter)
      get post_path(scheduled_post)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("The owner hasn't added care tasks yet")
    end
  end

  # Issue #100: post cards and button page actions
  describe "post card presentation and button actions" do
    before { log_in_as(owner) }

    it "index wraps each post in a card" do
      get posts_path

      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      post_card = doc.at_css(".post-card")
      expect(post_card).to be_present
      expect(post_card[:class].to_s.split).to include("card")
      expect(post_card.text).to include(owner_post.title)
      expect(post_card.text).to include(pet.name)
    end

    it "show renders Back and Edit with button classes" do
      get post_path(owner_post)

      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      back_button = doc.at_xpath("//a[contains(text(), 'Back to My Posts')]")
      edit_button = doc.at_xpath("//a[contains(text(), 'Edit post')]")

      expect(back_button).to be_present
      expect(back_button[:class].to_s.split).to include("btn")
      expect(edit_button).to be_present
      expect(edit_button[:class].to_s.split).to include("btn")
    end
  end

  describe "GET /posts/:id (Daily Schedule)" do
    let(:sitter) { create(:account, role_pet_owner: "0", role_caretaker: "1") }
    let(:scheduled_post) do
      create(:post,
             title: "Scheduled care",
             pet_owner_profile: owner.pet_owner_profile,
             pets: [ pet ],
             visibility: "public",
             start_date: Date.current + 7,
             end_date: Date.current + 9)
    end

    it "renders day rows and visit estimates when tasks are present" do
      feed = create(:care_task, pet: pet, name: "Feed", times_per_day: 2, duration: nil)
      walk = create(:care_task, pet: pet, name: "Walk", times_per_day: 1, duration: 30)
      scheduled_post.care_tasks << [ feed, walk ]

      log_in_as(sitter)
      get post_path(scheduled_post)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Daily Schedule")
      expect(response.body).to include("3 visits, about 30 min")
      expect(response.body).to include("Feed")
      expect(response.body).to include("Walk")
    end

    it "shows empty schedule message when no tasks are present" do
      log_in_as(sitter)
      get post_path(scheduled_post)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("The owner hasn't added care tasks yet")
    end
  end

  # Issue #39: overnight stays
  describe "overnight stays" do
    before { log_in_as(owner) }

    it "creates a multi-day post with overnight care and instructions" do
      expect {
        post posts_path, params: {
          post: {
            title: "Overnight weekend",
            pet_ids: [ pet.id ],
            start_date: Date.current + 5,
            end_date: Date.current + 7,
            service_type: "sitting",
            place: "owner_home",
            overnight: "1",
            overnight_instructions: "Guest bedroom with her favorite toy"
          }
        }
      }.to change(Post, :count).by(1)

      expect(response).to redirect_to(posts_path)
      created = Post.find_by(title: "Overnight weekend")
      expect(created.overnight?).to be(true)
      expect(created.overnight_instructions).to eq("Guest bedroom with her favorite toy")
    end

    it "updates a multi-day post with overnight care and displays it separately from daytime tasks" do
      multi_day_post = create(:post,
                              title: "Weekend care",
                              pet_owner_profile: owner.pet_owner_profile,
                              pets: [ pet ],
                              start_date: Date.current + 5,
                              end_date: Date.current + 7)
      daytime_task = create(:care_task, pet: pet, name: "Afternoon walk")
      multi_day_post.care_tasks << daytime_task

      patch post_path(multi_day_post), params: {
        post: {
          overnight: "1",
          overnight_instructions: "Guest bedroom with her favorite toy"
        }
      }

      expect(response).to redirect_to(posts_path)
      get post_path(multi_day_post)
      expect(response).to have_http_status(:ok)

      doc = Nokogiri::HTML(response.body)
      overnight_section = doc.at_css("#overnight-care-section")
      care_tasks_list = doc.at_css("#post-care-tasks-list")
      expect(overnight_section).to be_present
      expect(overnight_section.text).to include("Overnight: 2 nights")
      expect(overnight_section.text).to include("Guest bedroom with her favorite toy")
      expect(care_tasks_list.text).to include("Afternoon walk")
      expect(care_tasks_list.text).not_to include("Overnight: 2 nights")
    end

    it "rejects overnight care on a single-day post" do
      single_day_post = create(:post,
                               title: "Day visit",
                               pet_owner_profile: owner.pet_owner_profile,
                               pets: [ pet ],
                               start_date: Date.current + 5,
                               end_date: Date.current + 5)

      patch post_path(single_day_post), params: {
        post: { overnight: "1", overnight_instructions: "Stay over" }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Overnight care needs at least one night")
      expect(single_day_post.reload.overnight?).to be(false)
    end
  end

  # Issue #196 (Liam's review on !70): persisted avatars display on care requests and comments.
  describe "GET /posts/:id profile avatars" do
    before { log_in_as(owner) }

    it "displays persisted avatars for the post owner and commenters" do
      owner.skip_current_password_check = true
      owner.avatar.attach(
        io: File.open(Rails.root.join("spec/fixtures/files/mowgli.jpg")),
        filename: "mowgli.jpg",
        content_type: "image/jpeg"
      )
      owner.save!

      commenter = create(:account, first_name: "Sam", last_name: "Sitter")
      commenter.skip_current_password_check = true
      commenter.avatar.attach(
        io: File.open(Rails.root.join("spec/fixtures/files/mowgli.png")),
        filename: "mowgli.png",
        content_type: "image/png"
      )
      commenter.save!

      published = create(:post, visibility: "public", pet_owner_profile: owner.pet_owner_profile, pets: [ pet ])
      create(:comment, post: published, account: commenter, body: "Happy to help!")

      get post_path(published)

      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css(".host-avatar img.host-avatar__img")).to be_present
      expect(doc.at_css(".comment-avatar img.comment-avatar__img")).to be_present
    end
  end

  describe "GET /posts/:id banner highlight" do
    let(:viewer) { create(:account) }
    let(:other_owner) { create(:account).pet_owner_profile }
    let(:others_post) do
      create(:post, visibility: "public", pet_owner_profile: other_owner,
                    pets: [ create(:pet, pet_owner_profile: other_owner) ])
    end
    let(:own_post) do
      profile = viewer.pet_owner_profile
      create(:post, pet_owner_profile: profile, pets: [ create(:pet, pet_owner_profile: profile) ])
    end

    before { log_in_as(viewer) }

    def nav_state
      doc = Nokogiri::HTML(response.body)
      {
        browse: doc.at_xpath("//nav[@aria-label='Primary navigation']//a[normalize-space()='Browse']")[:class].to_s.split.include?("is-active"),
        owner_hub: doc.at_xpath("//button[contains(normalize-space(), 'Owner Hub')]")[:class].to_s.split.include?("is-active")
      }
    end

    it "keeps Browse active on someone else's post" do
      get post_path(others_post)

      expect(nav_state).to eq(browse: true, owner_hub: false)
    end

    it "marks Owner Hub active on your own post" do
      get post_path(own_post)

      expect(nav_state).to eq(browse: false, owner_hub: true)
    end
  end
end
