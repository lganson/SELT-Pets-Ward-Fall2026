class PetOwnerProfile < ApplicationRecord
  belongs_to :account
  # Removing an owner profile removes that owner's pets too.
  has_many :pets, dependent: :destroy
  has_many :posts, dependent: :destroy

  # An account has at most one owner profile (also enforced by a unique index).
  validates :account_id, uniqueness: { message: "already has an owner profile" }
end
