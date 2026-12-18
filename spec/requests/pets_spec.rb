# frozen_string_literal: true

require "rails_helper"

# Request specs for PetsController (issue #6): My Pets list and adding a pet.
# Only logged-in accounts with a pet owner profile can see or add pets.
RSpec.describe "Pets", type: :request do
  let(:owner) { create(:account) }
  let(:valid_params) { { pet: { name: "Mowgli", species: "Cat", breed: "Tabby", age: 3, care_notes: "Feed twice a day" } } }

  describe "when logged out" do
    it "redirects My Pets to the login page" do
      get pets_path

      expect(response).to redirect_to(login_path)
    end

    it "redirects the add-pet form to the login page" do
      get new_pet_path

      expect(response).to redirect_to(login_path)
    end

    it "does not create a pet" do
      expect { post pets_path, params: valid_params }.not_to change(Pet, :count)
      expect(response).to redirect_to(login_path)
    end
  end

  describe "GET /pets" do
    it "lists only the logged-in owner's pets" do
      create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli")
      create(:pet, name: "Someone Else's Dog")
      log_in_as(owner)

      get pets_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("My Pets")
      expect(response.body).to include("Mowgli")
      expect(response.body).not_to include("Someone Else's Dog")
    end
  end

  describe "GET /pets/new" do
    it "shows the add-pet form" do
      log_in_as(owner)

      get new_pet_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Add pet")
    end
  end

  describe "POST /pets" do
    before { log_in_as(owner) }

    it "creates a pet under the current owner and shows My Pets" do
      expect { post pets_path, params: valid_params }.to change(Pet, :count).by(1)

      pet = Pet.last
      expect(pet.pet_owner_profile).to eq(owner.pet_owner_profile)
      expect(response).to redirect_to(pets_path)
      follow_redirect!
      expect(response.body).to include("Mowgli")
    end

    it "rejects a pet without a name" do
      params = { pet: { name: "", species: "Cat" } }

      expect { post pets_path, params: params }.not_to change(Pet, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can&#39;t be blank")
    end

    it "ignores an owner profile id sent in the form" do
      other_owner = create(:account)
      params = { pet: valid_params[:pet].merge(pet_owner_profile_id: other_owner.pet_owner_profile.id) }

      post pets_path, params: params

      expect(Pet.last.pet_owner_profile).to eq(owner.pet_owner_profile)
    end

    it "creates a pet with a single inline care task" do
      params = {
        pet: {
          name: "Mowgli",
          species: "Cat",
          new_care_task: {
            name: "Brush",
            times_per_day: 1,
            duration: 10,
            notes: "Gentle brush",
            days_of_week: [ "Mon", "Wed" ]
          }
        }
      }

      expect { post pets_path, params: params }
        .to change(Pet, :count).by(1)
        .and change(CareTask, :count).by(1)

      pet = Pet.last
      expect(pet.care_tasks.count).to eq(1)
      task = pet.care_tasks.first
      expect(task.name).to eq("Brush")
      expect(task.duration).to eq(10)
      expect(task.notes).to eq("Gentle brush")
      expect(task.days_of_week).to eq(%w[Mon Wed])
    end

    it "creates a pet with multiple inline care tasks" do
      params = {
        pet: {
          name: "Mowgli",
          species: "Cat",
          new_care_tasks: [
            { name: "Morning Feed", times_per_day: 2 },
            { name: "Evening Walk", times_per_day: 1, duration: 30 }
          ]
        }
      }

      expect { post pets_path, params: params }
        .to change(Pet, :count).by(1)
        .and change(CareTask, :count).by(2)

      pet = Pet.last
      expect(pet.care_tasks.pluck(:name)).to match_array([ "Morning Feed", "Evening Walk" ])
    end

    it "does not create care tasks when pet validation fails and preserves submitted inline tasks" do
      params = {
        pet: {
          name: "",
          species: "Cat",
          new_care_task: { name: "Single Task", times_per_day: 2, notes: "Keep single" },
          new_care_tasks: [
            { name: "Morning Feed", times_per_day: 2, duration: 15, notes: "Half cup", days_of_week: %w[Mon Wed] }
          ]
        }
      }

      expect { post pets_path, params: params }
        .to change(Pet, :count).by(0)
        .and change(CareTask, :count).by(0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Morning Feed")
      expect(response.body).to include("Half cup")
      expect(response.body).to include("Keep single")
      expect(response.body).to include('name="pet[new_care_tasks][][name]"')
    end

    it "surfaces care task validation errors and rolls back pet creation when an inline task is invalid" do
      params = {
        pet: {
          name: "Mowgli",
          species: "Cat",
          new_care_tasks: [
            { name: "Bad Task", times_per_day: 0 }
          ]
        }
      }

      expect { post pets_path, params: params }
        .to change(Pet, :count).by(0)
        .and change(CareTask, :count).by(0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Times per day must be at least 1")
      expect(response.body).to include("Bad Task")
    end
  end

  # --- Managing a pet (issue #20) ---

  describe "managing your own pet" do
    let!(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli", care_notes: "Feed twice a day") }

    before { log_in_as(owner) }

    it "shows the pet's page" do
      get pet_path(pet)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Mowgli")
      expect(response.body).to include("Feed twice a day")
    end

    it "keeps line breaks in care notes on the pet's page" do
      pet.update!(care_notes: "Feed twice a day\nNo chicken")

      get pet_path(pet)

      expect(response.body).to include("Feed twice a day\n<br />No chicken")
    end

    it "shows the edit form" do
      get edit_pet_path(pet)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Save pet")
    end

    it "owner can update and destroy a pet" do
      patch pet_path(pet), params: { pet: { care_notes: "Allergic to chicken" } }

      expect(response).to redirect_to(pet_path(pet))
      expect(pet.reload.care_notes).to eq("Allergic to chicken")

      expect { delete pet_path(pet) }.to change(Pet, :count).by(-1)
      expect(response).to redirect_to(pets_path)
    end

    it "rejects an update that removes the name" do
      patch pet_path(pet), params: { pet: { name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can&#39;t be blank")
      expect(pet.reload.name).to eq("Mowgli")
    end
  end

  describe "someone else's pet" do
    let!(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli", care_notes: "Feed twice a day") }
    let(:other_user) { create(:account) }

    before { log_in_as(other_user) }

    it "other users get redirected" do
      get edit_pet_path(pet)

      expect(response).to redirect_to(pets_path)
      follow_redirect!
      expect(response.body).to include("You can only manage your own pets")
    end

    it "can't view the pet's page" do
      get pet_path(pet)

      expect(response).to redirect_to(pets_path)
    end

    it "can't update the pet" do
      patch pet_path(pet), params: { pet: { care_notes: "Hacked" } }

      expect(response).to redirect_to(pets_path)
      expect(pet.reload.care_notes).to eq("Feed twice a day")
    end

    it "can't remove the pet" do
      expect { delete pet_path(pet) }.not_to change(Pet, :count)
      expect(response).to redirect_to(pets_path)
    end
  end

  # Issue #49: care tasks stay owner-only, even though a co-manager can edit the pet.
  describe "care tasks on a shared pet" do
    let!(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli") }
    let!(:task) { create(:care_task, pet: pet, name: "Feed") }
    let(:co_manager) { create(:account) }
    let(:destroy_task) { { pet: { name: "Mowgli", care_tasks_attributes: [ { id: task.id, _destroy: "1" } ] } } }

    before { create(:pet_collaboration, :accepted, pet: pet, account: co_manager) }

    it "a co-manager can edit the pet but not delete its care tasks" do
      log_in_as(co_manager)

      expect { patch pet_path(pet), params: destroy_task.deep_merge(pet: { name: "Mowgli Jr" }) }
        .not_to change(CareTask, :count)

      expect(response).to redirect_to(pet_path(pet))
      expect(pet.reload.name).to eq("Mowgli Jr")
    end

    it "a co-manager can't rename the owner's care tasks" do
      log_in_as(co_manager)

      patch pet_path(pet), params: { pet: { name: "Mowgli", care_tasks_attributes: [ { id: task.id, name: "Skip" } ] } }

      expect(task.reload.name).to eq("Feed")
    end

    it "the owner can still delete them" do
      log_in_as(owner)

      expect { patch pet_path(pet), params: destroy_task }.to change(CareTask, :count).by(-1)
    end
  end

  describe "accounts without an owner profile" do
    let(:caretaker) { create(:account, role_pet_owner: nil, role_caretaker: "1") }

    before { log_in_as(caretaker) }

    it "cannot open the add-pet form" do
      get new_pet_path

      expect(response).to redirect_to(account_path)
      follow_redirect!
      expect(response.body).to include("You need a pet owner profile to manage pets")
    end

    it "cannot create a pet" do
      expect { post pets_path, params: valid_params }.not_to change(Pet, :count)
      expect(response).to redirect_to(account_path)
    end

    it "is told they can only manage their own pets when opening someone's pet" do
      pet = create(:pet, pet_owner_profile: owner.pet_owner_profile)

      get edit_pet_path(pet)

      expect(response).to redirect_to(account_path)
      follow_redirect!
      expect(response.body).to include("You can only manage your own pets")
    end
  end
end
