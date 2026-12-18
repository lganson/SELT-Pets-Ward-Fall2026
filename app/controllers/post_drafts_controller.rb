# frozen_string_literal: true

# Issue #99 (review on !30): "Edit" on one of a post's care tasks sends the Edit Post form here
# (POST /posts/:post_id/draft). The post's unsaved changes wait in the session while the owner edits
# the task, and Edit Post fills them back in on return. Nothing is saved until "Update Post".
class PostDraftsController < ApplicationController
  include PostEditing

  # The session is a cookie of about 4 KB, so only this much unsaved text is kept.
  MAX_DRAFT_TEXT = 1800

  before_action :require_login
  before_action :require_owner_profile
  before_action :set_own_post

  def create
    task = @post.care_tasks.find_by(id: params[:edit_task])
    return redirect_to(edit_post_path(@post), alert: "Task not found on post") unless task&.pet
    return show_draft_too_long if post_draft.to_h.values.sum { |value| value.to_s.bytesize } > MAX_DRAFT_TEXT

    session[:post_draft] = { "post_id" => @post.id, "fields" => post_draft.to_h, "pet_ids" => draft_pet_ids }
    redirect_to edit_pet_care_task_path(task.pet, task, return_to: edit_post_path(@post, restore_draft: 1))
  end

  private

  # Stay on Edit Post with the changes still filled in.
  def show_draft_too_long
    load_edit_data(@post.pets)
    @checked_pet_ids = draft_pet_ids
    flash.now[:alert] = "Unsaved changes over #{MAX_DRAFT_TEXT.to_fs(:delimited)} characters can't be kept while you edit " \
                        "a care task. Update Post first."
    render "posts/edit", status: :unprocessable_content
  end

  # The checked pets, from the page's JavaScript (selected_pet_ids) or the post form's own checkboxes.
  def draft_pet_ids
    raw_ids = params[:selected_pet_ids] || (params[:post].is_a?(ActionController::Parameters) && params[:post][:pet_ids])
    Array(raw_ids).map(&:to_i).reject(&:zero?)
  end
end
