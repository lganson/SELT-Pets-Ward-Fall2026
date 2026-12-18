# frozen_string_literal: true

# PostCareTasksController manages attaching and detaching a pet's CareTasks to/from a Post.
class PostCareTasksController < ApplicationController
  include PostEditing

  before_action :require_login
  before_action :require_owner_profile
  before_action :set_own_post

  # On Edit Post the "Add to Post" and "Add Care Task" buttons send add=saved or add=new, because both
  # sets of inputs are in the same form (issue #99).
  def create
    if params[:care_task_id].present? && params[:add] != "new"
      attach_existing_task
    elsif params[:care_task].present? && params[:add] != "saved"
      create_and_attach_task
    else
      back_to_edit(alert: "No task specified", status: :unprocessable_content)
    end
  end

  def destroy
    post_care_task = @post.post_care_tasks.find_by(care_task_id: params[:id])
    if post_care_task
      ActiveRecord::Base.transaction do
        post_care_task.destroy!
        sync_selected_pets
      end
      back_to_edit(notice: "Task removed from post", redirect_status: :see_other)
    else
      back_to_edit(alert: "Task not found on post", status: :unprocessable_content, redirect_status: :see_other)
    end
  end

  private

  def attach_existing_task
    task = owner_tasks.find_by(id: params[:care_task_id])
    unless task
      back_to_edit(alert: "Task not found", status: :unprocessable_content)
      return
    end

    unless effective_pets.include?(task.pet)
      load_edit_data(effective_pets)
      flash.now[:alert] = "Care task not found for the pets in this post"
      render "posts/edit", status: :unprocessable_content
      return
    end

    if @post.care_tasks.include?(task)
      load_edit_data(effective_pets)
      flash.now[:alert] = "Care task has already been added to this post"
      render "posts/edit", status: :unprocessable_content
      return
    end

    ActiveRecord::Base.transaction do
      sync_selected_pets
      @post.care_tasks << task
    end
    back_to_edit(notice: "Task added to post")
  end

  def create_and_attach_task
    pet = owner_pets.find_by(id: care_task_params[:pet_id])
    @care_task = CareTask.new(care_task_params.merge(pet: pet))

    unless pet
      load_edit_data(effective_pets)
      flash.now[:alert] = "Please select a pet"
      render "posts/edit", status: :unprocessable_content
      return
    end

    unless effective_pets.include?(pet)
      load_edit_data(effective_pets)
      flash.now[:alert] = "Please select a pet included in this post"
      render "posts/edit", status: :unprocessable_content
      return
    end

    unless @care_task.valid?
      load_edit_data(effective_pets)
      flash.now[:alert] = @care_task.errors.full_messages.to_sentence
      render "posts/edit", status: :unprocessable_content
      return
    end

    ActiveRecord::Base.transaction do
      sync_selected_pets
      @care_task.save!
      @post.care_tasks << @care_task
    end
    @care_task = nil # start the next new task from a blank form
    back_to_edit(notice: "Task added to post")
  end

  # Issue #99: when the post form's unsaved changes came along, show Edit Post again with them filled in
  # (nothing on the post is saved until "Update Post"). Otherwise go back to Edit Post as before.
  def back_to_edit(status: :ok, redirect_status: :found, **messages)
    if post_draft.present?
      messages.each { |type, message| flash.now[type] = message }
      load_edit_data(@post.pets)
      render "posts/edit", status: status
    else
      redirect_to edit_post_path(@post), status: redirect_status, **messages
    end
  end

  def owner_tasks
    CareTask.joins(:pet).where(pets: { pet_owner_profile_id: current_account.pet_owner_profile.id })
  end

  # Pets checked on the form: from the selected_pet_ids the page's JavaScript adds, or else from the
  # post form's own pet checkboxes (issue #99, the Add buttons submit the post form).
  def selected_pets_from_params
    raw_ids = if params.key?(:selected_pet_ids)
                params[:selected_pet_ids]
    elsif params[:post].is_a?(ActionController::Parameters) && params[:post].key?(:pet_ids)
                params[:post][:pet_ids]
    end
    return nil if raw_ids.nil?

    ids = Array(raw_ids).map(&:to_i).reject(&:zero?)
    owner_pets.where(id: ids)
  end

  def effective_pets
    @effective_pets ||= selected_pets_from_params || @post.pets
  end

  def sync_selected_pets
    selected_pets = selected_pets_from_params
    return unless selected_pets&.any?

    selected_ids = selected_pets.map(&:id).sort
    return if selected_ids == @post.pet_ids.sort

    @post.pets = selected_pets
    @post.purge_unselected_pet_care_tasks
  end

  def care_task_params
    params.require(:care_task).permit(:pet_id, :name, :times_per_day, :duration, :notes, days_of_week: [])
  end
end
