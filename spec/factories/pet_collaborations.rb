# frozen_string_literal: true

# Issue #49: an owner shares a pet with another account (the collaborator).
# The share is pending until the collaborator accepts it, like a friendship.
# Associations and traits in FactoryBot:
# https://thoughtbot.github.io/factory_bot/associations/summary.html
# https://thoughtbot.github.io/factory_bot/traits/summary.html
FactoryBot.define do
  factory :pet_collaboration do
    pet
    account { association :account }
    status { "pending" }

    trait :pending do
      status { "pending" }
    end

    trait :accepted do
      status { "accepted" }
    end
  end
end
