# frozen_string_literal: true

FactoryBot.define do
  factory :care_task do
    association :pet
    name { "Feed" }
    times_per_day { 2 }
    duration { 15 }
    notes { "Dry food only" }
  end

  factory :post_care_task do
    association :post
    association :care_task
  end
end
