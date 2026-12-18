# frozen_string_literal: true

FactoryBot.define do
  # Issue #43: the owner's review of the sitter on a settled booking.
  factory :review do
    booking { association :booking, :settled }
    pet_owner_profile { booking.post.pet_owner_profile }
    rating { 5 }
    body { "Great with Mowgli" }
  end
end
