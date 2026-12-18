# frozen_string_literal: true

# Issue #30: a sitter sends an offer on a published post (POST /posts/:post_id/offers),
# lists their offers (GET /offers) and withdraws a pending one (DELETE /offers/:id).
# Issue #31: the post's owner declines one (PATCH /offers/:id).
class OffersController < ApplicationController
  before_action :require_login
  before_action :require_sitter_profile, except: [ :update ]

  # GET /offers (My Offers)
  def index
    @offers = sitter_profile.offers.includes(:post).order(created_at: :desc)
  end

  # POST /posts/:post_id/offers
  def create
    post = Post.find_by(id: params[:post_id])
    # Private posts stay hidden, the same as on the post page (issue #35: PostPolicy decides for both).
    return render "posts/not_found", status: :not_found unless post && policy(post).show?

    offer = post.offers.build(offer_params.merge(caretaker_profile: sitter_profile))
    if offer.save
      redirect_to post_path(post), notice: "Offer sent"
    else
      redirect_to post_path(post), alert: offer.errors.full_messages.to_sentence
    end
  end

  # PATCH /offers/:id (issue #31: the post's owner declines a pending offer; accepting is BookingsController)
  def update
    offer = Offer.includes(post: :pet_owner_profile).find_by(id: params[:id])
    return redirect_to(posts_path, alert: "Offer not found", status: :see_other) unless offer&.post
    unless offer.post.pet_owner_profile.account_id == current_account.id
      return render plain: "Only the post's owner can decline offers", status: :forbidden
    end

    if params.dig(:offer, :status) == "declined" && offer.withdrawable?
      offer.update!(status: "declined")
      redirect_to post_path(offer.post), notice: "Offer declined"
    else
      redirect_to post_path(offer.post), alert: "Only a pending offer can be declined"
    end
  end

  # DELETE /offers/:id (withdraw). From the post page (from=post) it goes back to the post, else to My Offers.
  # On My Offers it also dismisses a withdrawn offer (Chris's review on !59).
  def destroy
    offer = sitter_profile.offers.find_by(id: params[:id])
    return redirect_to(offers_path, alert: "Offer not found", status: :see_other) unless offer

    back = params[:from] == "post" && offer.post ? post_path(offer.post) : offers_path
    if offer.withdrawable?
      offer.destroy
      redirect_to back, notice: "Offer withdrawn", status: :see_other
    elsif offer.withdrawn? && params[:from] != "post"
      offer.destroy
      redirect_to offers_path, notice: "Offer dismissed", status: :see_other
    else
      redirect_to back, alert: "Only a pending offer can be withdrawn", status: :see_other
    end
  end

  private

  def sitter_profile
    current_account.caretaker_profile
  end

  def require_sitter_profile
    return if sitter_profile.present?

    redirect_to account_path, alert: "Set up a sitter profile to make offers"
  end

  def offer_params
    params.fetch(:offer, {}).permit(:message, :amount)
  end
end
