# frozen_string_literal: true

# Issue #31: the owner accepted one offer on a post, so the post is booked with that sitter.
class Booking < ApplicationRecord
  include DollarAmounts

  belongs_to :post
  belongs_to :offer
  has_one :review, dependent: :destroy # issue #43, the owner's review of the sitter
  has_many :task_executions, dependent: :destroy # issue #40, the sitter's record of the care given

  # Also enforced by unique indexes on post_id and offer_id.
  validates :post_id, uniqueness: { message: "is already booked" }
  validate :offer_is_pending, on: :create
  validate :offer_is_on_this_post
  # Issue #38: what the owner owes is settled at acceptance. Also checked positive in the database.
  validate :agreed_price_unchanged, on: :update

  # Books the offer's post: accepts the offer and declines the post's other pending offers, all or nothing.
  def self.accept!(offer)
    transaction do
      booking = create!(post: offer.post, offer: offer, agreed_price_cents: offer.amount_cents)
      offer.update!(status: "accepted")
      offer.post.offers.pending.where.not(id: offer.id).update_all(status: "declined", updated_at: Time.current)
      booking
    end
  end

  # Issue #38, e.g. "Quoted $120 · Agreed $100", or "Agreed $100" when the post had no quoted price.
  # Nil for bookings made before agreed prices.
  def price_text
    return if agreed_price_cents.nil?

    agreed = "Agreed #{dollars(agreed_price_cents)}"
    quoted = post.total_price_cents
    quoted ? "Quoted #{dollars(quoted)} · #{agreed}" : agreed
  end

  # Issue #42: true once the owner has settled the agreed price.
  def settled?
    settled_at.present?
  end

  # Issue #42: charges the agreed price through the simulated gateway and records the reference.
  # Returns false with the reason in errors when it can't settle; a failed charge leaves it unsettled.
  def settle(gateway: SimulatedPaymentGateway)
    reason = cannot_settle_reason
    return fail_to_settle(reason) if reason

    reference = gateway.charge(agreed_price_cents)
    update!(settled_at: Time.current, payment_reference: reference)
  rescue SimulatedPaymentGateway::Unavailable
    fail_to_settle("Payment couldn't be completed. Try again later")
  end

  # Issue #157: true when the owner can settle now. The post page shows Settle payment only then.
  def settleable?
    cannot_settle_reason.nil?
  end

  # Issue #42, e.g. "Settled: $100". Nil until settled.
  def settled_text
    "Settled: #{dollars(agreed_price_cents)}" if settled?
  end

  # Issue #38: the owner and the booked sitter, the two people who agreed on the price.
  def involves?(account)
    [ post.pet_owner_profile.account_id, offer.caretaker_profile.account_id ].include?(account.id)
  end

  private

  def cannot_settle_reason
    return "This booking is already settled" if settled?
    return "This booking has no agreed price to settle" if agreed_price_cents.nil?

    "You can settle from the stay's last day" unless last_day_reached?
  end

  # Issue #185: settling opens on the stay's last day, so the owner can pay when the sitter finishes.
  # Date.current uses the app's Central time zone (#158).
  def last_day_reached?
    post.end_date.present? && Date.current >= post.end_date
  end

  def fail_to_settle(reason)
    errors.add(:base, reason)
    false
  end

  def agreed_price_unchanged
    return unless agreed_price_cents_changed? && agreed_price_cents_was.present?

    errors.add(:base, "The agreed price can't be changed after acceptance")
  end

  def offer_is_pending
    return if offer.nil? || offer.withdrawable?

    errors.add(:base, "That offer is no longer pending")
  end

  def offer_is_on_this_post
    return if offer.nil? || offer.post_id == post_id

    errors.add(:offer, "must be on this post")
  end
end
