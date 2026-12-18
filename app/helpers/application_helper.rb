# frozen_string_literal: true

module ApplicationHelper
  # Guards against unsaved blobs when a pet form re-renders with validation errors.
  def pet_has_persisted_photo?(pet)
    pet&.photo&.attached? && pet.photo.blob&.persisted?
  end
end
