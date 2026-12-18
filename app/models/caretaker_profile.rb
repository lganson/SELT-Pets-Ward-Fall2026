class CaretakerProfile < ApplicationRecord
  belongs_to :account

  # An account has at most one sitter profile (also enforced by a unique index).
  validates :account_id, uniqueness: { message: "already has a sitter profile" }

  # Issue #98: businesses may show a name; individual sitters leave it blank.
  # allow_blank skips the check for nil or ""
  validates :business_name, length: { maximum: 100 }, allow_blank: true

  # Issue #30: offers this sitter made on published posts.
  has_many :offers, dependent: :destroy
  # Issue #115: bookings and booked posts for this sitter
  has_many :bookings, through: :offers
  has_many :booked_posts, through: :bookings, source: :post
  # Issue #43: owners' reviews of this sitter's settled bookings
  has_many :reviews, through: :bookings
  # Issue #40: care tasks this sitter recorded (also removed with their bookings above)
  has_many :task_executions, dependent: :destroy

  # Issue #43: worked out from the reviews each time, so it is never out of date. Nil before any reviews.
  def average_rating
    reviews.average(:rating)&.round(1)
  end

  def review_count
    reviews.count
  end

  # e.g. "4.5 stars (2 reviews)". Nil before any reviews.
  # One query for both numbers, since each offer on posts#show shows this (review on !46).
  def rating_text
    average, count = reviews.pick(Arel.sql("AVG(reviews.rating)"), Arel.sql("COUNT(*)"))
    return if count.zero?

    average = average.round(1)
    "#{format("%g", average)} #{"star".pluralize(average)} (#{count} #{"review".pluralize(count)})"
  end
end
