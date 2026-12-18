# frozen_string_literal: true

FactoryBot.define do
  factory :comment do
    post do
      profile = create(:account).pet_owner_profile
      create(:post, visibility: "public", pet_owner_profile: profile, pets: [ create(:pet, pet_owner_profile: profile) ])
    end
    account
    body { "Is the cat OK with dogs?" }
  end
end
