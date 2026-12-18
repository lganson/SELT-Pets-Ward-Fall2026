# frozen_string_literal: true

require "rails_helper"

# Model specs for PetOwnerProfile (issue #13): an owner profile belongs to one account,
# and an account has at most one.
RSpec.describe PetOwnerProfile, type: :model do
  it "belongs to one user" do
    profile = create(:pet_owner_profile)

    expect(profile.account.pet_owner_profile).to eq(profile)
  end

  it "is invalid without an account" do
    profile = build(:pet_owner_profile, account: nil)

    expect(profile).not_to be_valid
  end

  it "a user has at most one of each profile" do
    account = create(:account)
    second = build(:pet_owner_profile, account: account)

    expect(second).not_to be_valid
    expect(second.errors[:account_id]).to include("already has an owner profile")
  end

  it "removes its posts when destroyed" do
    account = create(:account)
    pet = create(:pet, pet_owner_profile: account.pet_owner_profile)
    create(:post, pet_owner_profile: account.pet_owner_profile, pets: [ pet ])

    expect { account.pet_owner_profile.destroy }.to change(Post, :count).by(-1)
  end


  # Issue #97: leaving an owner profile takes its pets and posts with it (dependent: :destroy).
  it "destroying it removes its pets and posts" do
    profile = create(:account).pet_owner_profile
    pet = create(:pet, pet_owner_profile: profile)
    create(:post, pet_owner_profile: profile, pets: [ pet ])

    expect { profile.destroy }.to change(Pet, :count).by(-1).and change(Post, :count).by(-1)
  end
end
