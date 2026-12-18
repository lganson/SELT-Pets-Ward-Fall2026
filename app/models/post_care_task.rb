# frozen_string_literal: true

# Join model linking a care request Post to a Pet's CareTask.
class PostCareTask < ApplicationRecord
  belongs_to :post
  belongs_to :care_task

  validates :care_task_id, uniqueness: { scope: :post_id, message: "has already been added to this post" }
  validate :care_task_belongs_to_post_owner_and_pets

  private

  def care_task_belongs_to_post_owner_and_pets
    return if post.blank? || care_task.blank? || care_task.pet.blank?

    pet = care_task.pet
    if pet.pet_owner_profile_id != post.pet_owner_profile_id
      errors.add(:care_task, "must belong to the post owner")
      return
    end

    pet_included = post.pets.include?(pet) || (pet.id.present? && post.pet_ids.include?(pet.id))
    errors.add(:care_task, "must belong to a pet included in this post") unless pet_included
  end
end
