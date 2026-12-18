# frozen_string_literal: true

require "rails_helper"

# Issue #49: request specs for PetCollaborationsController.
# The owner shares (POST) and revokes (DELETE); the collaborator accepts (PATCH) or declines (DELETE).
RSpec.describe "Pet collaborations", type: :request do
  let(:owner) { create(:account, first_name: "Olive") }
  let(:helper) { create(:account, first_name: "Hank") }
  let(:stranger) { create(:account, first_name: "Stan") }
  let(:pet) { create(:pet, name: "Mowgli", pet_owner_profile: owner.pet_owner_profile) }

  describe "when logged out" do
    it "redirects to the login page and shares nothing" do
      expect { post pet_collaborations_path(pet), params: { email: helper.email } }
        .not_to change(PetCollaboration, :count)

      expect(response).to redirect_to(login_path)
    end
  end

  describe "POST /pets/:pet_id/collaborations" do
    it "lets the owner share the pet as a pending share, matching the email in any case" do
      log_in_as(owner)

      expect { post pet_collaborations_path(pet), params: { email: " #{helper.email.upcase} " } }
        .to change(PetCollaboration, :count).by(1)

      expect(response).to redirect_to(pet_path(pet))
      expect(flash[:notice]).to eq("Mowgli was shared with #{helper.name}. They need to accept it.")
      expect(PetCollaboration.last).to have_attributes(pet: pet, account: helper, status: "pending")
    end

    it "doesn't let anyone but the owner share the pet" do
      create(:pet_collaboration, :accepted, pet: pet, account: helper)
      log_in_as(helper)

      expect { post pet_collaborations_path(pet), params: { email: stranger.email } }
        .not_to change(PetCollaboration, :count)

      expect(response).to redirect_to(pet_path(pet))
      expect(flash[:alert]).to eq("Only the owner can share this pet")
    end

    it "says so when no account uses the email" do
      log_in_as(owner)

      expect { post pet_collaborations_path(pet), params: { email: "nobody@example.com" } }
        .not_to change(PetCollaboration, :count)

      expect(flash[:alert]).to eq("No account uses that email")
    end

    it "refuses an account with no pet owner profile, since it couldn't open My Pets" do
      sitter_only = create(:account, role_pet_owner: "0", role_caretaker: "1")
      log_in_as(owner)

      expect { post pet_collaborations_path(pet), params: { email: sitter_only.email } }
        .not_to change(PetCollaboration, :count)

      expect(response).to redirect_to(pet_path(pet))
      expect(flash[:alert]).to eq("That person needs a pet owner profile to help manage pets")
    end

    it "refuses sharing the pet with the owner" do
      log_in_as(owner)

      expect { post pet_collaborations_path(pet), params: { email: owner.email } }
        .not_to change(PetCollaboration, :count)

      expect(flash[:alert]).to eq("You can't share a pet with yourself")
    end

    it "says so when the pet doesn't exist" do
      log_in_as(owner)

      post pet_collaborations_path(pet_id: 0), params: { email: helper.email }

      expect(response).to redirect_to(pets_path)
      expect(flash[:alert]).to eq("That pet wasn't found")
    end
  end

  describe "PATCH /pets/:pet_id/collaborations/:id" do
    let!(:share) { create(:pet_collaboration, pet: pet, account: helper) }

    it "lets the person it was shared with accept it" do
      log_in_as(helper)

      patch pet_collaboration_path(pet, share)

      expect(response).to redirect_to(pets_path)
      expect(flash[:notice]).to eq("You can now help manage Mowgli")
      expect(share.reload.status).to eq("accepted")
    end

    it "doesn't let someone else accept it" do
      log_in_as(stranger)

      patch pet_collaboration_path(pet, share)

      expect(flash[:alert]).to eq("That share wasn't found")
      expect(share.reload.status).to eq("pending")
    end

    it "doesn't let the owner accept it for them" do
      log_in_as(owner)

      patch pet_collaboration_path(pet, share)

      expect(share.reload.status).to eq("pending")
    end

    it "can't accept a share twice" do
      share.accept!
      log_in_as(helper)

      patch pet_collaboration_path(pet, share)

      expect(flash[:alert]).to eq("That share wasn't found")
    end
  end

  describe "DELETE /pets/:pet_id/collaborations/:id" do
    let!(:share) { create(:pet_collaboration, :accepted, pet: pet, account: helper) }

    it "lets the owner stop sharing" do
      log_in_as(owner)

      expect { delete pet_collaboration_path(pet, share) }.to change(PetCollaboration, :count).by(-1)

      expect(response).to redirect_to(pet_path(pet))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Mowgli is no longer shared with #{helper.name}")
    end

    it "lets the collaborator decline or leave" do
      log_in_as(helper)

      expect { delete pet_collaboration_path(pet, share) }.to change(PetCollaboration, :count).by(-1)

      expect(response).to redirect_to(pets_path)
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("You're no longer helping manage Mowgli")
    end

    it "doesn't let someone else remove the share" do
      log_in_as(stranger)

      expect { delete pet_collaboration_path(pet, share) }.not_to change(PetCollaboration, :count)

      expect(response).to redirect_to(pets_path)
      expect(flash[:alert]).to eq("That share wasn't found")
    end
  end
end
