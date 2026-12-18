# frozen_string_literal: true

# Issue #34: Comment on care request posts.
class Comment < ApplicationRecord
  belongs_to :post
  belongs_to :account

  validates :body, presence: true, length: { maximum: 1000 }

  def editable_by?(user)
    return false unless user

    account_id == user.id
  end

  def deletable_by?(user)
    return false unless user

    account_id == user.id || post&.pet_owner_profile&.account_id == user.id
  end
end
