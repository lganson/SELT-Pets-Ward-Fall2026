# frozen_string_literal: true

# Shared lookup for controllers that display or act on a post visible to the current user
# (PostPolicy#show?: their own post, a published one, a friends-only one from a friend, or one they're booked on).
module PostViewable
  extend ActiveSupport::Concern

  private

  def set_viewable_post
    post = Post.find_by(id: params[:post_id] || params[:id])
    profile = current_account&.pet_owner_profile
    @owns_post = post.present? && profile.present? && post.pet_owner_profile_id == profile.id
    # Issue #35: PostPolicy decides (friends see friends-only posts, the booked sitter keeps access).
    @post = post if post && policy(post).show?
    return if @post

    render "posts/not_found", status: :not_found
  end
end
