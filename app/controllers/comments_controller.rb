# frozen_string_literal: true

# Issue #34: Comments on care request posts.
class CommentsController < ApplicationController
  include PostViewable

  before_action :require_login
  before_action :set_viewable_post
  before_action :authorize_commenter, only: :create
  before_action :set_comment, only: %i[edit update destroy]
  before_action :authorize_author, only: %i[edit update]
  before_action :authorize_destroy, only: %i[destroy]

  # POST /posts/:post_id/comments
  def create
    @comment = @post.comments.build(comment_params.merge(account: current_account))
    if @comment.save
      redirect_to post_path(@post), notice: "Comment added"
    else
      redirect_to post_path(@post), alert: @comment.errors.full_messages.to_sentence
    end
  end

  # GET /posts/:post_id/comments/:id/edit
  def edit; end

  # PATCH /posts/:post_id/comments/:id
  def update
    if @comment.update(comment_params)
      redirect_to post_path(@post), notice: "Comment updated"
    else
      render :edit, status: :unprocessable_content
    end
  end

  # DELETE /posts/:post_id/comments/:id
  def destroy
    @comment.destroy
    redirect_to post_path(@post), notice: "Comment deleted", status: :see_other
  end

  private

  def authorize_commenter
    policy = CommentPolicy.new(current_account, @post)
    return if policy.create?

    render plain: policy.restriction_message, status: :forbidden
  end

  def set_comment
    @comment = @post.comments.find_by(id: params[:id])
    return if @comment

    redirect_to post_path(@post), alert: "Comment not found", status: :see_other
  end

  def authorize_author
    return if @comment.editable_by?(current_account)

    render plain: "You are not authorized to edit this comment", status: :forbidden
  end

  def authorize_destroy
    return if @comment.deletable_by?(current_account)

    render plain: "You are not authorized to delete this comment", status: :forbidden
  end

  def comment_params
    params.require(:comment).permit(:body)
  end
end
