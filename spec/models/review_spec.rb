# frozen_string_literal: true

require "rails_helper"

# Issue #43: an owner rates and reviews the sitter once a booking is settled.
# A string describe, so this file loads before the Review model exists (test first).
RSpec.describe "Review", type: :model do
  let(:booking) { create(:booking, :settled) }
  let(:owner_profile) { booking.post.pet_owner_profile }

  def review_for(booking, **attributes)
    Review.new({ booking: booking, pet_owner_profile: booking.post.pet_owner_profile,
                 rating: 5, body: "Great with Mowgli" }.merge(attributes))
  end

  it "saves a review of a settled booking" do
    review = review_for(booking)

    expect(review.save).to be(true)
    expect(booking.reload.review).to eq(review)
  end

  it "rating is 1 to 5" do
    expect(review_for(booking, rating: 1)).to be_valid
    expect(review_for(booking, rating: 5)).to be_valid

    [ 0, 6, nil ].each do |rating|
      review = review_for(booking, rating: rating)
      expect(review).not_to be_valid
      expect(review.errors[:rating]).to include("must be 1 to 5 stars")
    end
  end

  it "the review text is required and at most 1000 characters" do
    expect(review_for(booking, body: "a" * 1000)).to be_valid

    blank = review_for(booking, body: "  ")
    expect(blank).not_to be_valid
    expect(blank.errors[:body]).to include("can't be blank")

    too_long = review_for(booking, body: "a" * 1001)
    expect(too_long).not_to be_valid
    expect(too_long.errors[:body]).to include("is too long (maximum is 1000 characters)")
  end

  it "one review per booking" do
    review_for(booking).save!
    second = review_for(booking, body: "Still great")

    expect(second).not_to be_valid
    expect(second.errors[:booking_id]).to include("already has a review")
  end

  it "only the booking's owner can review" do
    someone_else = create(:account).pet_owner_profile
    review = review_for(booking, pet_owner_profile: someone_else)

    expect(review).not_to be_valid
    expect(review.errors.full_messages).to include("Only the booking's owner can review")
  end

  it "only after settlement" do
    unsettled = create(:booking)
    review = review_for(unsettled)

    expect(review).not_to be_valid
    expect(review.errors.full_messages).to include("You can review once payment is settled")
  end

  it "goes away with its booking" do
    review_for(booking).save!

    expect { booking.destroy }.to change(Review, :count).by(-1)
  end

  # AGENTS.md rule 9: the database backs the model rules. One database error per example,
  # because an error aborts the test's transaction.
  it "the database rejects a rating outside 1 to 5" do
    expect { review_for(booking, rating: 6).save!(validate: false) }
      .to raise_error(ActiveRecord::StatementInvalid, /reviews_rating_range/)
  end

  it "the database rejects review text over 1000 characters" do
    expect { review_for(booking, body: "a" * 1001).save!(validate: false) }
      .to raise_error(ActiveRecord::StatementInvalid, /reviews_body_length/)
  end

  it "the database rejects a second review of the same booking" do
    review_for(booking).save!

    expect { review_for(booking).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
