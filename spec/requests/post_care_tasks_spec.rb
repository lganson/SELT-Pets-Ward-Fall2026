# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PostCareTasks", type: :request do
  let(:owner_account) { FactoryBot.create(:account) }
  let(:owner_profile) { owner_account.pet_owner_profile }
  let(:pet) { FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Mowgli") }
  let(:post_record) { FactoryBot.create(:post, pet_owner_profile: owner_profile, pets: [ pet ]) }
  let(:pet_task) { FactoryBot.create(:care_task, pet: pet, name: "Feed", times_per_day: 2) }

  let(:other_account) { FactoryBot.create(:account, email: "other@example.com") }
  let(:other_profile) { other_account.pet_owner_profile }
  let(:other_pet) { FactoryBot.create(:pet, pet_owner_profile: other_profile, name: "Baloo") }
  let(:other_post) { FactoryBot.create(:post, pet_owner_profile: other_profile, pets: [ other_pet ]) }

  describe "POST /posts/:post_id/care_tasks" do
    context "when logged in as post owner" do
      before do
        post "/login", params: { email: owner_account.email, password: "SecurePassword123!" }
      end

      it "attaches an existing pet care task to the post" do
        expect {
          post post_care_tasks_path(post_record), params: { care_task_id: pet_task.id }
        }.to change(post_record.care_tasks, :count).by(1)

        expect(response).to redirect_to(edit_post_path(post_record))
        follow_redirect!
        expect(response.body).to include("Task added to post")
        expect(response.body).to include("Feed x 2/day")
      end

      it "creates a new care task for a pet and attaches it to the post" do
        expect {
          post post_care_tasks_path(post_record), params: {
            care_task: {
              pet_id: pet.id,
              name: "Walk",
              times_per_day: 1,
              duration: 30,
              notes: "Leash by door"
            }
          }
        }.to change(pet.care_tasks, :count).by(1).and change(post_record.care_tasks, :count).by(1)

        expect(response).to redirect_to(edit_post_path(post_record))
        follow_redirect!
        expect(response.body).to include("Task added to post")
        expect(response.body).to include("Walk x 1/day, 30 min")
      end

      it "creates a new weekly care task with days_of_week and attaches it to the post" do
        expect {
          post post_care_tasks_path(post_record), params: {
            care_task: {
              pet_id: pet.id,
              name: "Brush Teeth",
              times_per_day: 1,
              days_of_week: %w[Tue Thu],
              notes: "Chicken flavored paste"
            }
          }
        }.to change(pet.care_tasks, :count).by(1).and change(post_record.care_tasks, :count).by(1)

        expect(response).to redirect_to(edit_post_path(post_record))
        follow_redirect!
        expect(response.body).to include("Brush Teeth x 2/week on Tue, Thu")
      end

      it "rejects adding duplicate care task to the post with 422" do
        post_record.care_tasks << pet_task

        expect {
          post post_care_tasks_path(post_record), params: { care_task_id: pet_task.id }
        }.not_to change(post_record.care_tasks, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Care task has already been added to this post")
      end

      it "rejects invalid parameters when creating a new task with 422" do
        expect {
          post post_care_tasks_path(post_record), params: {
            care_task: {
              pet_id: pet.id,
              name: "",
              times_per_day: 0
            }
          }
        }.not_to change(post_record.care_tasks, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Name can&#39;t be blank")
        expect(response.body).to include("Times per day must be at least 1")
      end

      it "redirects when no task parameter is provided" do
        post post_care_tasks_path(post_record), params: {}
        expect(response).to redirect_to(edit_post_path(post_record))
        follow_redirect!
        expect(response.body).to include("No task specified")
      end

      it "redirects when specified care task is not found" do
        post post_care_tasks_path(post_record), params: { care_task_id: 999_999 }
        expect(response).to redirect_to(edit_post_path(post_record))
        follow_redirect!
        expect(response.body).to include("Task not found")
      end

      it "rejects attaching a care task belonging to a pet not included in the post" do
        unselected_pet = FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo")
        unselected_task = FactoryBot.create(:care_task, pet: unselected_pet, name: "Baloo Honey")

        expect {
          post post_care_tasks_path(post_record), params: { care_task_id: unselected_task.id }
        }.not_to change(post_record.care_tasks, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Care task not found for the pets in this post")
      end

      it "rejects creating a task when pet is not found or not owned" do
        post post_care_tasks_path(post_record), params: {
          care_task: { pet_id: 999_999, name: "Walk", times_per_day: 1 }
        }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Please select a pet")
      end

      it "rejects creating a care task for a pet not included in the post" do
        unselected_pet = FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo")

        expect {
          post post_care_tasks_path(post_record), params: {
            care_task: { pet_id: unselected_pet.id, name: "Baloo Honey", times_per_day: 1 }
          }
        }.not_to change(post_record.care_tasks, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Please select a pet included in this post")
      end

      it "syncs selected_pet_ids when attaching a task for a newly checked pet on edit post" do
        new_pet = FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo")
        new_pet_task = FactoryBot.create(:care_task, pet: new_pet, name: "Baloo Honey")

        expect {
          post post_care_tasks_path(post_record), params: {
            care_task_id: new_pet_task.id,
            selected_pet_ids: [ pet.id, new_pet.id ]
          }
        }.to change(post_record.care_tasks, :count).by(1)

        expect(response).to redirect_to(edit_post_path(post_record))
        expect(post_record.reload.pets).to match_array([ pet, new_pet ])
        expect(post_record.care_tasks).to include(new_pet_task)
      end

      it "does not purge unselected pet tasks or change post pets when adding an invalid care task fails" do
        post_record.care_tasks << pet_task
        new_pet = FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo")

        post post_care_tasks_path(post_record), params: {
          selected_pet_ids: [ new_pet.id ],
          care_task: {
            pet_id: new_pet.id,
            name: "",
            times_per_day: 0,
            duration: 25,
            days_of_week: %w[Mon Fri],
            notes: "Keep these notes"
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(post_record.reload.pets).to eq([ pet ])
        expect(post_record.care_tasks).to eq([ pet_task ])
        expect(response.body).to include("Keep these notes")
        expect(response.body).to include('value="0"')
        expect(response.body).to include('value="25"')
        expect(response.body).to include('id="post_edit_care_task_day_mon" value="Mon" checked="checked"')
      end

      it "does not purge unselected pet tasks when clicking Add to Post with no task selected" do
        post_record.care_tasks << pet_task
        new_pet = FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo")

        post post_care_tasks_path(post_record), params: {
          selected_pet_ids: [ new_pet.id ],
          care_task_id: ""
        }

        expect(response).to redirect_to(edit_post_path(post_record))
        expect(post_record.reload.pets).to eq([ pet ])
        expect(post_record.care_tasks).to eq([ pet_task ])
      end

      it "preserves zero checked pets on 422 when empty selected_pet_ids sentinel is submitted" do
        post post_care_tasks_path(post_record), params: {
          selected_pet_ids: [ "" ],
          care_task: { pet_id: "", name: "Walk", times_per_day: 1 }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Please select a pet")
        expect(response.body).to include("-- Select a pet above first --")
        expect(response.body).not_to include("<option value=\"#{pet.id}\">#{pet.name}</option>")
        expect(response.body).not_to include("checked=\"checked\"")
      end

      # Issue #99: the post's unsaved changes come along with the care task and are shown again, not saved.
      it "adding a care task from the post form keeps the post's unsaved fields" do
        post post_care_tasks_path(post_record), params: {
          post: { title: "Holiday care", pet_ids: [ pet.id ] },
          care_task: { pet_id: pet.id, name: "Walk", times_per_day: 1 }
        }
        follow_redirect! if response.redirect?

        expect(response.body).to include("Walk x 1/day")
        expect(response.body).to include('value="Holiday care"')
        expect(post_record.reload.title).not_to eq("Holiday care")
      end

      it "keeps an unsaved quoted price when adding a care task" do
        post post_care_tasks_path(post_record), params: {
          post: { quoted_price: "40", price_unit: "per_day", pet_ids: [ pet.id ] },
          care_task_id: pet_task.id
        }

        expect(response.body).to include('value="40"')
        expect(response.body).to include('<option selected="selected" value="per_day">')
        expect(post_record.reload.quoted_price_cents).to be_nil
      end

      it "keeps the post's unsaved fields when adding a saved care task" do
        post post_care_tasks_path(post_record), params: {
          post: { title: "Holiday care", pet_ids: [ pet.id ] },
          care_task_id: pet_task.id
        }
        follow_redirect! if response.redirect?

        expect(response.body).to include("Feed x 2/day")
        expect(response.body).to include('value="Holiday care"')
        expect(post_record.reload.title).not_to eq("Holiday care")
      end

      it "adds the new care task, not the selected saved one, when Add Care Task is pressed" do
        saved_task_id = pet_task.id
        expect {
          post post_care_tasks_path(post_record, add: "new"), params: {
            post: { title: "Holiday care", pet_ids: [ pet.id ] },
            care_task_id: saved_task_id,
            care_task: { pet_id: pet.id, name: "Walk", times_per_day: 1 }
          }
        }.to change(pet.care_tasks, :count).by(1)

        expect(post_record.reload.care_tasks.map(&:name)).to eq([ "Walk" ])
      end

      # The Add buttons send the Edit Post form to this action, so its CSRF token must be valid here too.
      # Forgery protection is off in the test environment, so turn it on for this example.
      it "accepts the Edit Post form's CSRF token when adding a care task" do
        ActionController::Base.allow_forgery_protection = true
        get edit_post_path(post_record)
        form = Nokogiri::HTML(response.body).at_css("form#edit-post-form")
        token = form.at_css("input[name='authenticity_token']")["value"]

        post post_care_tasks_path(post_record, add: "new"), params: {
          authenticity_token: token,
          post: { title: "Holiday care", pet_ids: [ pet.id ] },
          care_task: { pet_id: pet.id, name: "Walk", times_per_day: 1 }
        }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Task added to post")
      ensure
        ActionController::Base.allow_forgery_protection = false
      end

      it "keeps the post's unsaved fields when the new care task is invalid" do
        post post_care_tasks_path(post_record), params: {
          post: { title: "Holiday care", pet_ids: [ pet.id ] },
          care_task: { pet_id: pet.id, name: "", times_per_day: 1 }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('value="Holiday care"')
        expect(post_record.reload.title).not_to eq("Holiday care")
      end

      it "prevents attaching care tasks to another owner's post" do
        expect {
          post post_care_tasks_path(other_post), params: { care_task_id: pet_task.id }
        }.not_to change(other_post.care_tasks, :count)

        expect(response).to have_http_status(:not_found)
      end
    end

    context "when logged in without owner profile" do
      let(:sitter_only_account) { FactoryBot.create(:account, role_pet_owner: "0", role_caretaker: "1") }

      before do
        post "/login", params: { email: sitter_only_account.email, password: "SecurePassword123!" }
      end

      it "redirects to account path" do
        post post_care_tasks_path(post_record), params: { care_task_id: pet_task.id }
        expect(response).to redirect_to(account_path)
      end
    end

    context "when not logged in" do
      it "redirects to login path" do
        post post_care_tasks_path(post_record), params: { care_task_id: pet_task.id }
        expect(response).to redirect_to(login_path)
      end
    end
  end

  describe "DELETE /posts/:post_id/care_tasks/:id" do
    before do
      post_record.care_tasks << pet_task
    end

    context "when logged in as post owner" do
      before do
        post "/login", params: { email: owner_account.email, password: "SecurePassword123!" }
      end

      it "removes the care task from the post without deleting the pet's care task" do
        expect {
          delete post_care_task_path(post_record, pet_task)
        }.to change(post_record.care_tasks, :count).by(-1)
        expect(CareTask.exists?(pet_task.id)).to be(true)

        expect(response).to redirect_to(edit_post_path(post_record))
        follow_redirect!
        expect(response.body).to include("Task removed from post")
      end

      # Issue #99 review: Remove also sends the post form, so its unsaved changes stay on the page.
      it "keeps the post's unsaved fields when removing a care task" do
        delete post_care_task_path(post_record, pet_task), params: { post: { title: "Holiday care", pet_ids: [ pet.id ] } }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Task removed from post")
        expect(response.body).to include('value="Holiday care"')
        expect(post_record.reload.care_tasks).to be_empty
        expect(post_record.title).not_to eq("Holiday care")
      end

      it "handles removing a non-attached task gracefully" do
        unattached_task = FactoryBot.create(:care_task, pet: pet, name: "Play")
        delete post_care_task_path(post_record, unattached_task)

        expect(response).to redirect_to(edit_post_path(post_record))
        follow_redirect!
        expect(response.body).to include("Task not found on post")
      end

      it "syncs selected_pet_ids and purges unchecked pet tasks when removing a task" do
        baloo = FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo")
        baloo_task = FactoryBot.create(:care_task, pet: baloo, name: "Baloo Honey")
        post_record.pets << baloo
        post_record.care_tasks << baloo_task

        delete post_care_task_path(post_record, pet_task), params: { selected_pet_ids: [ pet.id ] }

        expect(response).to redirect_to(edit_post_path(post_record))
        expect(post_record.reload.pets).to eq([ pet ])
        expect(post_record.care_tasks).to be_empty
      end

      it "attaches and removes care tasks on a legacy post missing Sprint 2 attributes without 500" do
        legacy_post = FactoryBot.create(:post, pet_owner_profile: owner_profile, pets: [ pet ])
        legacy_post.update_columns(start_date: nil, end_date: nil, service_type: nil, place: nil)
        baloo = FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo")
        baloo_task = FactoryBot.create(:care_task, pet: baloo, name: "Baloo Honey")

        expect {
          post post_care_tasks_path(legacy_post), params: {
            care_task_id: baloo_task.id,
            selected_pet_ids: [ pet.id, baloo.id ]
          }
        }.to change(legacy_post.care_tasks, :count).by(1)

        expect(response).to redirect_to(edit_post_path(legacy_post))
        expect(legacy_post.reload.pets).to match_array([ pet, baloo ])

        expect {
          delete post_care_task_path(legacy_post, baloo_task), params: {
            selected_pet_ids: [ pet.id ]
          }
        }.to change(legacy_post.care_tasks, :count).by(-1)

        expect(response).to redirect_to(edit_post_path(legacy_post))
        expect(legacy_post.reload.pets).to eq([ pet ])
      end
    end

    context "when logged in as another user" do
      before do
        post "/login", params: { email: other_account.email, password: "SecurePassword123!" }
      end

      it "prevents removing care task from another owner's post" do
        expect {
          delete post_care_task_path(post_record, pet_task)
        }.not_to change(post_record.care_tasks, :count)

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
