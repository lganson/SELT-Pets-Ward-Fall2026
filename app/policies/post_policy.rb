# frozen_string_literal: true

# Issue #35: who can see a post. Browse, public profiles, the post page and offers all use this one rule:
# - the owner always sees their own post
# - public: anyone logged in
# - friends only: the owner's accepted friends (a pending request doesn't count)
# - private: only the owner
# - the booked sitter keeps access to the post they're booked on
class PostPolicy
  attr_reader :account, :post

  # Pundit passes the logged in account (pundit_user in ApplicationController) and the post.
  def initialize(account, post)
    @account = account
    @post = post
  end

  # The post page (PostsController#show) and sending an offer (OffersController#create).
  def show?
    return false if account.nil? || post.nil?
    return true if owner? || post.published? || booked_sitter?
    post.friends_only? && post.pet_owner_profile.account.friends_with?(account)
  end

  # shrinks a list of posts (Browse, public profiles) to the ones show? would allow, in one db query
  class Scope
    def initialize(account, scope)
      @account = account
      @scope = scope
    end

    # Each where is one rule from the list  or joins them:
    def resolve
      return scope.none if account.nil?
      scope.where(visibility: "public")
           .or(scope.where(visibility: "friends_only", pet_owner_profile_id: owner_profile_ids(account.friends.select(:id))))
           .or(scope.where(pet_owner_profile_id: owner_profile_ids(account.id)))
           .or(scope.where(id: booked_post_ids))
    end

    private

    attr_reader :account, :scope

    # A subquery, so the friends list never has to be loaded into Ruby:
    def owner_profile_ids(account_ids)
      PetOwnerProfile.where(account_id: account_ids).select(:id)
    end

    def booked_post_ids
      Booking.joins(offer: :caretaker_profile).where(caretaker_profiles: { account_id: account.id }).select(:post_id)
    end
  end

  private

  def owner?
    post.pet_owner_profile.account_id == account.id
  end

  # Booking#involves? is true for the owner and the booked sitter (issue #38).
  def booked_sitter?
    post.booking.present? && post.booking.involves?(account)
  end
end
