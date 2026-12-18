# frozen_string_literal: true

require "rails_helper"

# Issue #99 review: Edit on a post's care task keeps the post's unsaved changes in the session
# until the owner comes back to Edit Post.
RSpec.describe "PostDrafts", type: :request do
  let(:owner_account) { FactoryBot.create(:account) }
  let(:owner_profile) { owner_account.pet_owner_profile }
  let(:pet) { FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Mowgli") }
  let(:baloo) { FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Baloo") }
  let(:post_record) { FactoryBot.create(:post, title: "Weekend care", pet_owner_profile: owner_profile, pets: [ pet ]) }
  let(:pet_task) { FactoryBot.create(:care_task, pet: pet, name: "Feed", times_per_day: 2) }
  let(:other_account) { FactoryBot.create(:account, email: "other@example.com") }

  def log_in(account)
    post "/login", params: { email: account.email, password: "SecurePassword123!" }
  end

  def edit_task_with_draft(post_params, task: pet_task)
    post post_draft_path(post_record, edit_task: task.id), params: { post: post_params }
  end

  before { post_record.care_tasks << pet_task }

  context "as the post's owner" do
    before { log_in(owner_account) }

    it "keeps the unsaved post and opens the care task's edit page" do
      edit_task_with_draft({ title: "Holiday care", pet_ids: [ pet.id ] })

      expect(response).to redirect_to(edit_pet_care_task_path(pet, pet_task, return_to: edit_post_path(post_record, restore_draft: 1)))
      expect(post_record.reload.title).to eq("Weekend care")
    end

    it "fills the unsaved post back in when I return to Edit Post" do
      edit_task_with_draft({ title: "Holiday care", instructions: "Back door key", pet_ids: [ pet.id, baloo.id ] })
      get edit_post_path(post_record, restore_draft: 1)

      expect(response.body).to include('value="Holiday care"')
      expect(response.body).to include("Back door key")
      expect(response.body).to match(/value="#{baloo.id}"[^>]*checked="checked"|checked="checked"[^>]*value="#{baloo.id}"/)
      expect(post_record.reload.title).to eq("Weekend care")
    end

    it "fills an unsaved quoted price back in" do
      edit_task_with_draft({ quoted_price: "40", price_unit: "per_day" })
      get edit_post_path(post_record, restore_draft: 1)

      expect(response.body).to include('value="40"')
      expect(response.body).to include('<option selected="selected" value="per_day">')
    end

    it "uses the draft only once" do
      edit_task_with_draft({ title: "Holiday care" })
      get edit_post_path(post_record, restore_draft: 1)
      get edit_post_path(post_record, restore_draft: 1)

      expect(response.body).not_to include('value="Holiday care"')
    end

    it "drops the draft when I open Edit Post some other way" do
      edit_task_with_draft({ title: "Holiday care" })
      get edit_post_path(post_record)
      expect(response.body).not_to include('value="Holiday care"')

      get edit_post_path(post_record, restore_draft: 1)
      expect(response.body).not_to include('value="Holiday care"')
    end

    it "doesn't fill another post's Edit page with the draft" do
      other_post = FactoryBot.create(:post, title: "Other care", pet_owner_profile: owner_profile, pets: [ pet ])
      edit_task_with_draft({ title: "Holiday care" })
      get edit_post_path(other_post, restore_draft: 1)

      expect(response.body).to include('value="Other care"')
    end

    it "keeps up to 1,800 characters through editing the task" do
      title = "Holiday care"
      instructions = "a" * (1800 - title.length)
      edit_task_with_draft({ title: title, instructions: instructions })
      patch pet_care_task_path(pet, pet_task), params: {
        care_task: { name: "Feed twice" }, return_to: edit_post_path(post_record, restore_draft: 1)
      }
      follow_redirect!

      expect(response.body).to include("Care task updated")
      expect(response.body).to include(instructions)
    end

    it "stays on Edit Post with the changes when they are over 1,800 characters" do
      edit_task_with_draft({ title: "Holiday care", instructions: "a" * 1800 })

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("over 1,800 characters")
      expect(response.body).to include('value="Holiday care"')
      expect(session[:post_draft]).to be_nil
    end

    it "doesn't open a care task that isn't on the post" do
      other_task = FactoryBot.create(:care_task, pet: pet, name: "Walk")
      edit_task_with_draft({ title: "Holiday care" }, task: other_task)

      expect(response).to redirect_to(edit_post_path(post_record))
      follow_redirect!
      expect(response.body).to include("Task not found on post")
    end
  end

  it "shows Post not found for another owner's post" do
    log_in(other_account)
    edit_task_with_draft({ title: "Holiday care" })

    expect(response).to have_http_status(:not_found)
  end

  it "redirects logged-out visitors to the login page" do
    edit_task_with_draft({ title: "Holiday care" })

    expect(response).to redirect_to(login_path)
  end
end
