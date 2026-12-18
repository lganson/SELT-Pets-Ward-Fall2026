# frozen_string_literal: true

# Issue #45: a pet care tip a user shares with everyone, often started from a chatbot answer (#44).
class PetTip < ApplicationRecord
  # Keep in sync with the pet_tips_*_max_length database checks and the form's maxlength.
  MAX_TITLE_LENGTH = 150
  MAX_BODY_LENGTH = 2000
  MAX_IMAGE_URL_LENGTH = 500
  SAFE_IMAGE_URL = /\A(?:https?:\/\/\S+|\/sample_pets\/\S+)\z/i
  # Pet photos picked from the chat the tip came from (PetTipDraft). Keep in sync with PetTipDraft::MAX_PHOTOS.
  MAX_PHOTOS = 4

  belongs_to :account
  # The pets' own photo blobs are attached, not copied. Deleting the tip or the pet leaves the
  # other's photo alone: ActiveStorage::Blob#purge skips a blob another attachment still uses.
  has_many_attached :photos

  validates :title, presence: true, length: { maximum: MAX_TITLE_LENGTH }
  validates :body, presence: true, length: { maximum: MAX_BODY_LENGTH }
  validates :image_url, length: { maximum: MAX_IMAGE_URL_LENGTH },
                        format: { with: SAFE_IMAGE_URL, message: "must be a valid image URL" },
                        allow_blank: true
  validate :photos_within_limit
  validate :visuals_within_limit

  # The id breaks a tie between two tips made in the same second.
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  private

  def photos_within_limit
    errors.add(:photos, "can't be more than #{MAX_PHOTOS}") if photos.size > MAX_PHOTOS
  end

  # Mirrors the pet_tips_visuals_is_array and pet_tips_visuals_max_count checks.
  def visuals_within_limit
    if !visuals.is_a?(Array)
      errors.add(:visuals, "must be a list")
    elsif visuals.size > PetTipVisuals::MAX_PER_TIP
      errors.add(:visuals, "can't be more than #{PetTipVisuals::MAX_PER_TIP}")
    end
  end
end
