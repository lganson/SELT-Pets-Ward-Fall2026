# frozen_string_literal: true

# Issue #33: a friend request from one account to another. Pending until the addressee accepts.
FactoryBot.define do
  factory :friendship do
    requester { association :account }
    addressee { association :account }
    status { "pending" }

    trait :pending do
      status { "pending" }
    end

    trait :accepted do
      status { "accepted" }
    end
  end
end
