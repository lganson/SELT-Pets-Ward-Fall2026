# frozen_string_literal: true

# Shared by the controllers behind the Edit Post page's care task buttons (PostCareTasksController,
# PostDraftsController): find the owner's post and show Edit Post again with its unsaved changes (issue #99).
module PostEditing
  extend ActiveSupport::Concern

  private

  # The post's unsaved field values from the Edit Post form (pets are handled separately).
  def post_draft
    @post_draft ||= if params[:post].is_a?(ActionController::Parameters)
                      params[:post].permit(*Post::DRAFT_FIELDS)
    else
                      {}
    end
  end

  def load_edit_data(pets_scope = @post.pets)
    @pets = owner_pets
    @post_pets = pets_scope.order(:name)
    @checked_pet_ids = pets_scope.pluck(:id) if params.key?(:selected_pet_ids)
    @post_care_tasks = @post.care_tasks.includes(:pet).order(:created_at, :id)
    @available_tasks = CareTask.where(pet_id: pets_scope.select(:id))
                               .where.not(id: @post.care_task_ids)
                               .includes(:pet)
                               .order(:name)
    @post.assign_attributes(post_draft) # shown on the form, not saved
  end

  def set_own_post
    @post = current_account.pet_owner_profile.posts.find_by(id: params[:post_id])
    return if @post

    render "posts/not_found", status: :not_found
  end

  def require_owner_profile
    return if current_account&.pet_owner_profile.present?

    flash[:alert] = "Set up an owner profile to post care requests"
    redirect_to account_path
  end

  def owner_pets
    current_account.pet_owner_profile.pets.order(:name)
  end
end
