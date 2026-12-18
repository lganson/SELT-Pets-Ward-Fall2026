FactoryBot.define do
  factory :account do
    first_name { "Ava" }
    last_name { "Example" }
    sequence(:email) { |n| "account#{n}@example.com" }
    password { "SecurePassword123!" }
    password_confirmation { "SecurePassword123!" }
    privacy_level { "standard" }
    role_pet_owner { "1" }

    trait :with_pet_owner_profile do
      after(:build) do |account|
        if account.respond_to?(:pet_owner_profile) && account.pet_owner_profile.nil?
          account.build_pet_owner_profile
        end
      end
    end

    trait :with_caretaker_profile do
      after(:build) do |account|
        if account.respond_to?(:caretaker_profile) && account.caretaker_profile.nil?
          account.build_caretaker_profile
        end
      end
    end
  end

  factory :user, parent: :account
end
