# frozen_string_literal: true

# Issue #49: the pet's owner shares it with another account (the collaborator).
# Pending until the collaborator accepts; once accepted they can view and edit the pet
# but not remove it or change who it's shared with (see PetPolicy).
class PetCollaboration < ApplicationRecord
  # Keep in sync with the pet_collaborations_status_in_list database check.
  STATUSES = %w[pending accepted].freeze

  # https://guides.rubyonrails.org/v7.2/association_basics.html#the-belongs-to-association
  belongs_to :pet
  belongs_to :account

  # https://guides.rubyonrails.org/v7.2/active_record_querying.html#scopes
  scope :pending, -> { where(status: "pending") }
  scope :accepted, -> { where(status: "accepted") }

  validates :status, inclusion: { in: STATUSES }
  # Also enforced by the unique index on [pet_id, account_id].
  validate :one_per_pet_and_account
  validate :not_the_owner
  # A co-manager opens the pet from My Pets, which needs a pet owner profile.
  validate :collaborator_is_pet_owner

  def accepted?
    status == "accepted"
  end

  # Only the collaborator should call this; PetCollaborationsController checks who is accepting.
  def accept!
    update!(status: "accepted")
  end

  private

  # https://guides.rubyonrails.org/v7.2/active_record_validations.html#custom-methods
  def one_per_pet_and_account
    return if pet_id.nil? || account_id.nil?
    return unless PetCollaboration.where(pet_id: pet_id, account_id: account_id).where.not(id: id).exists?

    errors.add(:base, "This pet is already shared with that person")
  end

  # The owner already manages the pet, so sharing it with them makes no sense.
  # safe navigation (&.) skips the check when the pet or its profile is missing:
  # https://docs.ruby-lang.org/en/3.3/syntax/calling_methods_rdoc.html#label-Safe+Navigation+Operator
  def not_the_owner
    return if account_id.nil? || pet&.pet_owner_profile&.account_id != account_id

    errors.add(:base, "You can't share a pet with yourself")
  end

  def collaborator_is_pet_owner
    return if account.nil? || account.pet_owner_profile.present?

    errors.add(:base, "That person needs a pet owner profile to help manage pets")
  end
end
