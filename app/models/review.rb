# frozen_string_literal: true

# Issue #43: a pet owner rates (1 to 5 stars) and reviews the sitter once a booking is settled.
# The sitter's rating is worked out from these (CaretakerProfile#average_rating).
class Review < ApplicationRecord
  belongs_to :booking
  belongs_to :pet_owner_profile # who wrote it, always the booked post's owner

  # Also enforced by check constraints and a unique index on booking_id.
  validates :rating, inclusion: { in: 1..5, message: "must be 1 to 5 stars" }
  validates :body, presence: true, length: { maximum: 1000 }
  validates :booking_id, uniqueness: { message: "already has a review" }
  validate :booking_is_settled
  validate :reviewer_owns_booking

  # e.g. "5 stars", "1 star"
  def stars_text
    "#{rating} #{'star'.pluralize(rating)}"
  end

  private

  def booking_is_settled
    return if booking.nil? || booking.settled?

    errors.add(:base, "You can review once payment is settled")
  end

  def reviewer_owns_booking
    return if booking.nil? || pet_owner_profile_id == booking.post.pet_owner_profile_id

    errors.add(:base, "Only the booking's owner can review")
  end
end
