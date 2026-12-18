# frozen_string_literal: true

FactoryBot.define do
  factory :post do
    pet_owner_profile { create(:account).pet_owner_profile }
    title { "Weekend care" }
    visibility { "private" }
    # Relative to today so the "start can't be in the past" rule never trips (issue #19).
    start_date { Date.current + 7 }
    end_date { start_date + 2 }
    service_type { "sitting" } # issue #22
    place { "owner_home" } # issue #21
  end
end
