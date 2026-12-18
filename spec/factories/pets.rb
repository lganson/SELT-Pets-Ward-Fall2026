# frozen_string_literal: true

FactoryBot.define do
  factory :pet do
    # The account factory signs up as a pet owner, so creating one also creates its owner profile.
    pet_owner_profile { create(:account).pet_owner_profile }
    name { "Mowgli" }
    species { "Cat" }
    breed { "Tabby" }
    age { 3 }
    care_notes { "Feed twice a day" }
  end
end
