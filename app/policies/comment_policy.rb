# frozen_string_literal: true

# Issue #36: Controls who is allowed to comment on a post (everyone, friends_only, off).
class CommentPolicy
  attr_reader :account, :post

  def initialize(account, post)
    @account = account
    @post = post
  end

  def create?
    return false unless account && post

    case post.comment_permission
    when "everyone"
      true
    when "friends_only"
      owner == account || owner&.friends_with?(account)
    else
      false
    end
  end

  def restriction_message
    case post&.comment_permission
    when "off"
      "Comments are turned off for this post"
    when "friends_only"
      "Only the owner's friends can comment"
    end
  end

  private

  def owner
    @owner ||= post.pet_owner_profile&.account
  end
end
