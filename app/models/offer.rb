# frozen_string_literal: true

# Issue #30: a sitter's offer to take a published post. The owner accepts or declines it in #31.
class Offer < ApplicationRecord
  include DollarAmounts

  # Keep in sync with the offers_status_in_list database check.
  # Issue #155: "withdrawn" means the owner deleted the post while the offer was pending.
  STATUSES = %w[pending accepted declined withdrawn].freeze

  # Optional only for a withdrawn offer, whose post was deleted (post_must_exist below).
  belongs_to :post, optional: true
  belongs_to :caretaker_profile
  has_one :booking, dependent: :destroy # issue #31, when this offer was accepted

  scope :pending, -> { where(status: "pending") }

  # Issue #38: a new offer starts at the post's quoted price for the whole stay.
  after_initialize :default_amount_from_post, if: :new_record?

  validates :status, inclusion: { in: STATUSES }
  validate :post_must_exist
  validates :message, length: { maximum: 1000 }
  # Issue #38. Also enforced by the offers_amount_positive database check.
  validates :amount, presence: true, numericality: { greater_than: 0, allow_blank: true }, on: :create
  validate :one_offer_per_sitter, on: :create
  validate :not_on_own_post, on: :create
  validate :post_is_published, on: :create
  validate :post_not_booked, on: :create

  # A sitter can take back an offer until the owner answers it.
  def withdrawable?
    status == "pending"
  end

  # Issue #155
  def withdrawn?
    status == "withdrawn"
  end

  # Issue #155, shown on My Offers once the post is gone.
  def withdrawn_text
    "Withdrawn: the owner deleted #{post_title}" if withdrawn?
  end

  # e.g. "Pending"
  def status_name
    status.humanize
  end

  # Issue #38: the price in dollars as typed on the form, e.g. "100" or "40.50".
  def amount
    return @amount_input if defined?(@amount_input)
    return if amount_cents.nil?

    (amount_cents % 100).zero? ? (amount_cents / 100).to_s : format("%.2f", amount_cents / 100.0)
  end

  # Takes dollars from the form and stores cents. Text that isn't a number is kept for the error message.
  def amount=(value)
    @amount_input = value
    self.amount_cents = (BigDecimal(value.to_s.strip) * 100).round
  rescue ArgumentError, FloatDomainError # "lots", or "NaN" / "Infinity", which can't be rounded to cents
    self.amount_cents = nil
  end

  # e.g. "$100". Nil for offers sent before prices (#38).
  def amount_text
    dollars(amount_cents) if amount_cents
  end

  private

  # The same "Post must exist" as a required belongs_to, except for a withdrawn offer.
  # Also enforced by the offers_post_present_unless_withdrawn database check.
  def post_must_exist
    errors.add(:post, :required) if post.nil? && !withdrawn?
  end

  def default_amount_from_post
    return if defined?(@amount_input) || amount_cents.present? || post.nil?

    self.amount_cents = post.total_price_cents
  end

  # Also enforced by a unique index on post and sitter profile.
  def one_offer_per_sitter
    return if post.nil? || caretaker_profile.nil?
    return unless Offer.exists?(post_id: post.id, caretaker_profile_id: caretaker_profile.id)

    errors.add(:base, "You already made an offer on this post")
  end

  def not_on_own_post
    return if post.nil? || caretaker_profile.nil?
    return unless post.pet_owner_profile.account_id == caretaker_profile.account_id

    errors.add(:base, "You can't make an offer on your own post")
  end

  def post_not_booked
    return if post.nil? || !post.booked?

    errors.add(:base, "This post is already booked")
  end

  # Issue #35: a friend can also offer on a friends-only post. PostPolicy is the same rule the post page uses.
  def post_is_published
    return if post.nil? || post.published?
    return if post.friends_only? && PostPolicy.new(caretaker_profile&.account, post).show?

    errors.add(:base, "Offers can only be made on published posts")
  end
end
