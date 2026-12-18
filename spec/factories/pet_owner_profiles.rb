# frozen_string_literal: true

FactoryBot.define do
  factory :pet_owner_profile do
    # The account factory signs up as a pet owner by default, so use a caretaker-only
    # account here to leave room for this owner profile.
    account { create(:account, role_pet_owner: nil, role_caretaker: "1") }
  end
end
