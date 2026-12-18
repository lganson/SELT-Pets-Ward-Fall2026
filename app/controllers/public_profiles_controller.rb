# frozen_string_literal: true

# PublicProfilesController shows another user's profile (issue #16): their name and
# profiles, plus only the personal details they set to public. It is read-only;
# managing your own account stays on My Account (AccountsController).
class PublicProfilesController < ApplicationController
  before_action :require_login

  # GET /public_profiles/:id
  def show
    @account = Account.find_by(id: params[:id])
    return head :not_found unless @account

    # A sitter-only account has no owner profile, so fall back to empty lists.
    owner_profile = @account.pet_owner_profile
    @pets = owner_profile ? owner_profile.pets.includes(:care_tasks).with_attached_photo.order(:name) : Pet.none
    # Issue #35: public posts, plus friends-only ones when the viewer is their friend (PostPolicy).
    @published_posts = if owner_profile
                         policy_scope(owner_profile.posts.shared)
                           .includes({ pets: { photo_attachment: :blob } }, :booking)
                           .with_attached_image
                           .order(Arel.sql("start_date ASC NULLS LAST, created_at DESC"))
    else
                         Post.none
    end

    # Issue #43: reviews of this sitter's settled bookings, newest first.
    sitter = @account.caretaker_profile
    @reviews = sitter ? sitter.reviews.includes(pet_owner_profile: :account).order(created_at: :desc) : Review.none
    @sitter_bookings_count = sitter ? sitter.bookings.count : 0
    @sitter_rating_text = sitter&.rating_text
    # Issue #33: decides which friend button shows (Add friend, Request sent, Accept or Remove).
    @friendship = current_account.friendship_with(@account)
    # Friends you share with them, shown as "Friends with ..." under their name.
    @mutual_friends = current_account.mutual_friends_with(@account)
                                     .with_attached_avatar
                                     .order(:first_name, :last_name)
                                     .to_a
  end
end
