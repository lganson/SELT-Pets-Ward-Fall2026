# frozen_string_literal: true

FactoryBot.define do
  factory :offer do
    # A published post whose pet belongs to the post's owner.
    post do
      profile = create(:account).pet_owner_profile
      create(:post, visibility: "public", pet_owner_profile: profile, pets: [ create(:pet, pet_owner_profile: profile) ])
    end
    caretaker_profile
    message { "Happy to help!" }
    amount { "100" } # issue #38
    status { "pending" }
  end
end
