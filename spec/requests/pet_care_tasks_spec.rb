# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PetCareTasks", type: :request do
  let(:owner_account) { FactoryBot.create(:account) }
  let(:owner_profile) { owner_account.pet_owner_profile }
  let(:pet) { FactoryBot.create(:pet, pet_owner_profile: owner_profile, name: "Mowgli") }

  let(:other_account) { FactoryBot.create(:account, email: "other@example.com") }
  let(:other_profile) { other_account.pet_owner_profile }
  let(:other_pet) { FactoryBot.create(:pet, pet_owner_profile: other_profile, name: "Baloo") }

  describe "POST /pets/:pet_id/care_tasks" do
    context "when logged in as pet owner" do
      before do
        post "/login", params: { email: owner_account.email, password: "SecurePassword123!" }
      end

      it "creates a care task for the pet and redirects to pet show page" do
        expect {
          post pet_care_tasks_path(pet), params: {
            care_task: {
              name: "Walk",
              times_per_day: 2,
              duration: 30,
              notes: "Around the lake"
            }
          }
        }.to change(pet.care_tasks, :count).by(1)

        expect(response).to redirect_to(pet_path(pet))
        follow_redirect!
        expect(response.body).to include("Care task added")
        expect(response.body).to include("Walk x 2/day, 30 min")
        expect(response.body).to include("Around the lake")

        created = pet.care_tasks.last
        expect(created.name).to eq("Walk")
        expect(created.times_per_day).to eq(2)
        expect(created.duration).to eq(30)
        expect(created.notes).to eq("Around the lake")
      end

      it "creates a weekly care task with specific days of the week" do
        expect {
          post pet_care_tasks_path(pet), params: {
            care_task: {
              name: "Clean Litter",
              times_per_day: 1,
              days_of_week: %w[Mon Wed Fri],
              notes: "Scoop and top off"
            }
          }
        }.to change(pet.care_tasks, :count).by(1)

        expect(response).to redirect_to(pet_path(pet))
        follow_redirect!
        expect(response.body).to include("Clean Litter x 3/week on Mon, Wed, Fri")

        created = pet.care_tasks.last
        expect(created.days_of_week).to eq(%w[Mon Wed Fri])
        expect(created.times_per_week).to eq(3)
      end

      it "rejects duplicate care task name for the same pet with 422" do
        FactoryBot.create(:care_task, pet: pet, name: "Walk")

        expect {
          post pet_care_tasks_path(pet), params: {
            care_task: { name: "walk", times_per_day: 1 }
          }
        }.not_to change(CareTask, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Name has already been added for this pet")
      end

      it "rejects invalid parameters with 422" do
        expect {
          post pet_care_tasks_path(pet), params: {
            care_task: {
              name: "",
              times_per_day: 0,
              duration: 20,
              days_of_week: %w[Mon Wed],
              notes: "Warm water"
            }
          }
        }.not_to change(CareTask, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Name can&#39;t be blank")
        expect(response.body).to include("Times per day must be at least 1")
        expect(response.body).to include("Warm water")
        expect(response.body).to include('value="0"')
        expect(response.body).to include('value="20"')
        expect(response.body).to include('id="pet_care_task_day_mon" value="Mon" checked="checked"')
      end

      it "prevents adding care tasks to another owner's pet" do
        expect {
          post pet_care_tasks_path(other_pet), params: {
            care_task: { name: "Feed", times_per_day: 1 }
          }
        }.not_to change(CareTask, :count)

        expect(response).to redirect_to(pets_path)
        follow_redirect!
        expect(response.body).to include("You can only manage your own pets")
      end
    end

    context "when logged in without owner profile" do
      let(:sitter_only_account) { FactoryBot.create(:account, role_pet_owner: "0", role_caretaker: "1") }

      before do
        post "/login", params: { email: sitter_only_account.email, password: "SecurePassword123!" }
      end

      it "redirects to account path" do
        post pet_care_tasks_path(pet), params: { care_task: { name: "Feed", times_per_day: 1 } }
        expect(response).to redirect_to(account_path)
      end
    end

    context "when not logged in" do
      it "redirects to login path" do
        post pet_care_tasks_path(pet), params: { care_task: { name: "Feed", times_per_day: 1 } }
        expect(response).to redirect_to(login_path)
      end
    end
  end

  describe "DELETE /pets/:pet_id/care_tasks/:id" do
    let!(:task) { FactoryBot.create(:care_task, pet: pet, name: "Feed", times_per_day: 2) }

    context "when logged in as pet owner" do
      before do
        post "/login", params: { email: owner_account.email, password: "SecurePassword123!" }
      end

      it "deletes the care task and redirects to pet show page" do
        expect {
          delete pet_care_task_path(pet, task)
        }.to change(pet.care_tasks, :count).by(-1)

        expect(response).to redirect_to(pet_path(pet))
        follow_redirect!
        expect(response.body).to include("Care task removed")
      end

      it "handles deleting a non-existent task gracefully" do
        delete pet_care_task_path(pet, id: 999_999)
        expect(response).to redirect_to(pet_path(pet))
        follow_redirect!
        expect(response.body).to include("Task not found")
      end
    end

    context "when logged in as another user" do
      before do
        post "/login", params: { email: other_account.email, password: "SecurePassword123!" }
      end

      it "prevents deleting another owner's pet care task" do
        expect {
          delete pet_care_task_path(pet, task)
        }.not_to change(CareTask, :count)

        expect(response).to redirect_to(pets_path)
        follow_redirect!
        expect(response.body).to include("You can only manage your own pets")
      end
    end
  end

  describe "GET /pets/:pet_id/care_tasks/:id/edit" do
    let!(:task) { FactoryBot.create(:care_task, pet: pet, name: "Feed", times_per_day: 2, days_of_week: %w[Mon Wed Fri]) }

    context "when logged in as pet owner" do
      before do
        post "/login", params: { email: owner_account.email, password: "SecurePassword123!" }
      end

      it "renders the edit page with existing care task details" do
        get edit_pet_care_task_path(pet, task)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Edit Care Task for Mowgli")
        expect(response.body).to include("Feed")
      end

      it "preserves return_to parameter in the form and cancel link" do
        get edit_pet_care_task_path(pet, task, return_to: "/posts/42/edit")
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('value="/posts/42/edit"')
        expect(response.body).to include('href="/posts/42/edit"')
        expect(response.body).to include("Cancel and return to post")
      end

      it "uses HTTP referer when return_to param is omitted and referer is a post page" do
        get edit_pet_care_task_path(pet, task), headers: { "HTTP_REFERER" => "http://www.example.com/posts/42/edit" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('value="/posts/42/edit"')
        expect(response.body).to include("Cancel and return to post")
      end

      it "safely handles invalid return_to URI strings" do
        get edit_pet_care_task_path(pet, task, return_to: "http://[::1]:namedport")
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Cancel and return to pet")
      end

      it "redirects with alert when task is not found" do
        get edit_pet_care_task_path(pet, id: 999_999)
        expect(response).to redirect_to(pet_path(pet))
        follow_redirect!
        expect(response.body).to include("Task not found")
      end
    end

    context "when logged in as another user" do
      before do
        post "/login", params: { email: other_account.email, password: "SecurePassword123!" }
      end

      it "prevents accessing edit page for another user's pet care task" do
        get edit_pet_care_task_path(pet, task)
        expect(response).to redirect_to(pets_path)
        follow_redirect!
        expect(response.body).to include("You can only manage your own pets")
      end
    end

    context "when not logged in" do
      it "redirects to login path" do
        get edit_pet_care_task_path(pet, task)
        expect(response).to redirect_to(login_path)
      end
    end
  end

  describe "PATCH /pets/:pet_id/care_tasks/:id" do
    let!(:task) { FactoryBot.create(:care_task, pet: pet, name: "Old Feed", times_per_day: 1) }

    context "when logged in as pet owner" do
      before do
        post "/login", params: { email: owner_account.email, password: "SecurePassword123!" }
      end

      it "updates the care task and redirects to pet show page" do
        patch pet_care_task_path(pet, task), params: {
          care_task: {
            name: "Updated Feed",
            times_per_day: 3,
            days_of_week: %w[Mon Wed Fri],
            duration: 20,
            notes: "Extra scoops"
          }
        }

        expect(response).to redirect_to(pet_path(pet))
        follow_redirect!
        expect(response.body).to include("Care task updated")
        expect(response.body).to include("Updated Feed x 9/week on Mon, Wed, Fri, 20 min")

        task.reload
        expect(task.name).to eq("Updated Feed")
        expect(task.times_per_day).to eq(3)
        expect(task.days_of_week).to eq(%w[Mon Wed Fri])
        expect(task.duration).to eq(20)
        expect(task.notes).to eq("Extra scoops")
      end

      it "redirects to return_to destination when return_to is provided" do
        patch pet_care_task_path(pet, task), params: {
          care_task: { name: "Feed via Post" },
          return_to: "/posts/42/edit"
        }

        expect(response).to redirect_to("/posts/42/edit")
        expect(flash[:notice]).to eq("Care task updated")
        expect(task.reload.name).to eq("Feed via Post")
      end

      it "preserves return_to parameter when validation fails" do
        patch pet_care_task_path(pet, task), params: {
          care_task: { name: "" },
          return_to: "/posts/42/edit"
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('value="/posts/42/edit"')
        expect(response.body).to include('href="/posts/42/edit"')
      end

      it "ignores unsafe external return_to and redirects safely to pet show page" do
        patch pet_care_task_path(pet, task), params: {
          care_task: { name: "Safe Feed" },
          return_to: "http://malicious.example.com/steal"
        }

        expect(response).to redirect_to(pet_path(pet))
        expect(task.reload.name).to eq("Safe Feed")
      end

      it "ignores relative return_to paths outside /posts" do
        patch pet_care_task_path(pet, task), params: {
          care_task: { name: "Scoped Return" },
          return_to: "/logout"
        }

        expect(response).to redirect_to(pet_path(pet))
        expect(task.reload.name).to eq("Scoped Return")
      end

      it "rejects invalid update with 422" do
        patch pet_care_task_path(pet, task), params: {
          care_task: {
            name: "",
            times_per_day: 0
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Name can&#39;t be blank")
        expect(response.body).to include("Times per day must be at least 1")
        expect(task.reload.name).to eq("Old Feed")
      end

      it "handles updating non-existent task gracefully" do
        patch pet_care_task_path(pet, id: 999_999), params: { care_task: { name: "New Name" } }
        expect(response).to redirect_to(pet_path(pet))
        follow_redirect!
        expect(response.body).to include("Task not found")
      end
    end

    context "when logged in as another user" do
      before do
        post "/login", params: { email: other_account.email, password: "SecurePassword123!" }
      end

      it "prevents updating another owner's pet care task" do
        patch pet_care_task_path(pet, task), params: { care_task: { name: "Hacked" } }
        expect(response).to redirect_to(pets_path)
        expect(task.reload.name).to eq("Old Feed")
      end
    end
  end
end
