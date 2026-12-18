# frozen_string_literal: true

require "rails_helper"

# Issue #97: leave an owner profile (it has no editable fields).
RSpec.describe "Owner profiles", type: :request do
  let(:account) { create(:account) }

  describe "GET /owner_profile/leave" do
    it "warns how many pets and posts will be deleted" do
      profile = account.pet_owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      create(:post, pet_owner_profile: profile, pets: [ pet ])
      log_in_as(account)

      get leave_owner_profile_path

      expect(response.body).to include("This also deletes your 1 pet and 1 post")
    end
  end

  describe "DELETE /owner_profile" do
    it "destroys the profile" do
      log_in_as(account)

      expect { delete owner_profile_path }.to change(PetOwnerProfile, :count).by(-1)
      expect(response).to redirect_to(profile_path)
    end

    it "redirects to login when logged out" do
      account

      expect { delete owner_profile_path }.not_to change(PetOwnerProfile, :count)
      expect(response).to redirect_to(login_path)
    end
  end
end
