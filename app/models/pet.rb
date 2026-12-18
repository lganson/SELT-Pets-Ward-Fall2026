# frozen_string_literal: true

# A pet registered under an owner's PetOwnerProfile (issue #6, Req 2a).
# Name and species are required; breed, age, care notes and photo are optional.
class Pet < ApplicationRecord
  PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_PHOTO_SIZE = 5.megabytes

  belongs_to :pet_owner_profile
  has_many :post_pets, dependent: :destroy
  has_many :posts, through: :post_pets
  has_many :care_tasks, -> { order(:created_at, :id) }, dependent: :destroy
  # Issue #49: who the owner has shared this pet with. Only accepted shares make someone a co-manager.
  # https://guides.rubyonrails.org/v7.2/association_basics.html#the-has-many-through-association
  has_many :pet_collaborations, dependent: :destroy
  has_many :accepted_collaborations, -> { accepted }, class_name: "PetCollaboration", inverse_of: :pet
  has_many :co_managers, through: :accepted_collaborations, source: :account
  accepts_nested_attributes_for :care_tasks, reject_if: proc { |attrs| attrs["name"].blank? }, allow_destroy: true

  # Optional pet profile photo stored via Active Storage (Postgres via active_storage_db).
  has_one_attached :photo
  attr_accessor :remove_photo

  after_save :purge_photo_if_requested

  validates :name, presence: true
  validates :species, presence: true
  validates :age, numericality: { only_integer: true, greater_than_or_equal_to: 0, allow_nil: true }
  validate :photo_is_acceptable

  # The account that owns this pet through its owner profile.
  def owned_by?(account)
    account.present? && pet_owner_profile.account_id == account.id
  end

  # An account with an accepted share (issue #49). A pending share doesn't count yet.
  # exists? runs one small query instead of loading the shares:
  # https://api.rubyonrails.org/v7.2/classes/ActiveRecord/FinderMethods.html#method-i-exists-3F
  def co_managed_by?(account)
    account.present? && pet_collaborations.accepted.exists?(account_id: account.id)
  end

  private

  def photo_is_acceptable
    return unless photo.attached?

    unless PHOTO_CONTENT_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "must be a JPEG, PNG, or WebP image")
    end

    return unless photo.blob.byte_size > MAX_PHOTO_SIZE

    errors.add(:photo, "must be smaller than 5 MB")
  end

  def purge_photo_if_requested
    return unless ActiveModel::Type::Boolean.new.cast(remove_photo)
    return if attachment_changes["photo"].present?

    photo.purge_later if photo.attached?
  end
end
