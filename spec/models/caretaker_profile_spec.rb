# frozen_string_literal: true

require "rails_helper"

# Model specs for CaretakerProfile, the "sitter profile" (issue #13): it belongs to one
# account, an account has at most one, and it keeps the sitter's bio, services and area.
RSpec.describe CaretakerProfile, type: :model do
  it "belongs to one user" do
    profile = create(:caretaker_profile)

    expect(profile.account.caretaker_profile).to eq(profile)
  end

  it "is invalid without an account" do
    profile = build(:caretaker_profile, account: nil)

    expect(profile).not_to be_valid
  end

  it "a user has at most one of each profile" do
    account = create(:account, role_caretaker: "1")
    second = build(:caretaker_profile, account: account)

    expect(second).not_to be_valid
    expect(second.errors[:account_id]).to include("already has a sitter profile")
  end

  it "saves the bio, services offered and area" do
    profile = create(:caretaker_profile).reload

    expect(profile.bio).to eq("I love dogs")
    expect(profile.services_offered).to eq("Walking, Feeding")
    expect(profile.area).to eq("Iowa City")
  end

  it "has booked_posts through offers and bookings" do
    profile = create(:caretaker_profile)
    offer = create(:offer, caretaker_profile: profile)
    Booking.accept!(offer)

    expect(profile.booked_posts).to include(offer.post)
  end

  # Issue #98: the business name is optional and capped at 100 characters.
  it "business name is optional" do
    expect(build(:caretaker_profile, business_name: nil)).to be_valid
    expect(build(:caretaker_profile, business_name: "")).to be_valid
  end

  it "business name is at most 100 characters" do
    expect(build(:caretaker_profile, business_name: "a" * 100)).to be_valid

    too_long = build(:caretaker_profile, business_name: "a" * 101)
    expect(too_long).not_to be_valid
    expect(too_long.errors[:business_name]).to include("is too long (maximum is 100 characters)")
  end

  # Issue #43: the sitter's rating comes from reviews of their bookings, worked out each time.
  describe "rating" do
    let(:profile) { create(:caretaker_profile) }

    def review_of(profile, rating)
      create(:review, rating: rating, booking: create(:booking, :settled, offer: create(:offer, caretaker_profile: profile)))
    end

    it "has reviews through its bookings" do
      review = review_of(profile, 4)

      expect(profile.reviews).to contain_exactly(review)
    end

    it "has no rating before any reviews" do
      expect(profile.average_rating).to be_nil
      expect(profile.review_count).to eq(0)
      expect(profile.rating_text).to be_nil
    end

    it "average rating updates when a review is added" do
      review_of(profile, 5)
      expect(profile.average_rating).to eq(5)

      review_of(profile, 4)
      expect(profile.average_rating).to eq(4.5)
      expect(profile.review_count).to eq(2)
    end

    it "shows the rating as text" do
      review_of(profile, 5)
      expect(profile.rating_text).to eq("5 stars (1 review)")

      review_of(profile, 4)
      expect(profile.rating_text).to eq("4.5 stars (2 reviews)")
    end

    it "rounds the average to one decimal place" do
      [ 5, 5, 4 ].each { |rating| review_of(profile, rating) }

      expect(profile.rating_text).to eq("4.7 stars (3 reviews)")
    end

    # From review on !46: each offer on posts#show shows this, so it is one query, not two.
    it "works out the rating text with one query" do
      review_of(profile, 5)
      queries = 0
      counter = ->(*, payload) { queries += 1 unless %w[SCHEMA CACHE].include?(payload[:name]) }

      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { profile.rating_text }

      expect(queries).to eq(1)
    end
  end
end
