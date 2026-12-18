# frozen_string_literal: true

FactoryBot.define do
  # Issue #43: an accepted offer's booking, like Booking.accept! makes, at the offer's price.
  factory :booking do
    offer
    post { offer.post }
    agreed_price_cents { offer.amount_cents }

    after(:create) { |booking| booking.offer.update!(status: "accepted") }

    # Paid through the simulated gateway (#42). Set directly, because settling needs the stay to have ended.
    trait :settled do
      settled_at { Time.current }
      sequence(:payment_reference) { |n| format("SIM-PAY-TEST%08d", n) }
    end
  end
end
