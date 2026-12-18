# frozen_string_literal: true

# Issue #33: a friend request from requester to addressee. Pending until the addressee accepts;
# once accepted the two accounts are friends both ways (see Account#friends).
class Friendship < ApplicationRecord
  # Keep in sync with the friendships_status_in_list database check.
  STATUSES = %w[pending accepted].freeze

  # Both sides are Accounts, so class_name and foreign_key name the table and column:
  # https://guides.rubyonrails.org/v7.2/association_basics.html#class-name
  belongs_to :requester, class_name: "Account", inverse_of: :sent_friendships
  belongs_to :addressee, class_name: "Account", inverse_of: :received_friendships

  scope :pending, -> { where(status: "pending") }
  scope :accepted, -> { where(status: "accepted") }
  # Rows where the account is on either side.
  # https://guides.rubyonrails.org/v7.2/active_record_querying.html#or-conditions
  scope :involving, ->(account) { where(requester: account).or(where(addressee: account)) }
  # The row between two accounts, whichever of them sent it.
  scope :between, ->(one, other) { where(requester: one, addressee: other).or(where(requester: other, addressee: one)) }

  validates :status, inclusion: { in: STATUSES }
  # Also enforced by the friendships_not_self check and the index_friendships_on_pair unique index.
  validate :not_self
  validate :one_per_pair

  def accepted?
    status == "accepted"
  end

  # Only the addressee should call this; FriendshipsController checks who is accepting.
  def accept!
    update!(status: "accepted")
  end

  # The person on the other side of this friendship from the given account.
  def other_than(account)
    requester_id == account.id ? addressee : requester
  end

  private

  def not_self
    return if requester_id.nil? || requester_id != addressee_id

    errors.add(:base, "You can't friend yourself")
  end

  # https://guides.rubyonrails.org/v7.2/active_record_validations.html#custom-methods
  def one_per_pair
    return if requester.nil? || addressee.nil?
    return unless Friendship.between(requester, addressee).where.not(id: id).exists?

    errors.add(:base, "You already have a friend request with this person")
  end
end
