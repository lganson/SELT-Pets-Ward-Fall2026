# frozen_string_literal: true

FactoryBot.define do
  factory :caretaker_profile do
    # The account factory signs up as a pet owner only, so it has no caretaker profile yet.
    account { create(:account) }
    bio { "I love dogs" }
    services_offered { "Walking, Feeding" }
    area { "Iowa City" }
    # Issue #98: a pet care business that shows its name on its sitter profile.
    # https://thoughtbot.github.io/factory_bot/traits/summary.html
    trait :business do
      business_name { "Happy Paws Boarding" }
    end
  end
end
