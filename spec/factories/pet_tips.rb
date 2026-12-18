# frozen_string_literal: true

# Issue #45
FactoryBot.define do
  factory :pet_tip do
    account
    title { "Can cats eat chocolate?" }
    body { "Keep chocolate out of reach" }
  end
end
