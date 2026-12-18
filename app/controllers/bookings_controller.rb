# frozen_string_literal: true

# Issue #31: the post's owner accepts an offer (POST /offers/:offer_id/booking), which books the post.
# Issue #32: My Bookings dashboard for pet owners and sitters (GET /bookings).
class BookingsController < ApplicationController
  before_action :require_login

  # GET /bookings
  def index
    @owner_bookings = if current_account.pet_owner_profile
                        Booking.joins(:post)
                               .where(posts: { pet_owner_profile_id: current_account.pet_owner_profile.id })
                               .includes(post: [ :pets, { image_attachment: :blob } ], offer: { caretaker_profile: :account })
                               .order(created_at: :desc)
    else
                        []
    end

    @sitter_bookings = if current_account.caretaker_profile
                         Booking.joins(:offer)
                                .where(offers: { caretaker_profile_id: current_account.caretaker_profile.id })
                                .includes(post: [ :pets, { image_attachment: :blob }, { pet_owner_profile: :account } ])
                                .order(created_at: :desc)
    else
                         []
    end
  end

  def create
    offer = Offer.includes(post: :pet_owner_profile).find_by(id: params[:offer_id])
    return redirect_to(posts_path, alert: "Offer not found", status: :see_other) unless offer&.post
    unless offer.post.pet_owner_profile.account_id == current_account.id
      return render plain: "Only the post's owner can accept offers", status: :forbidden
    end
    return redirect_to(post_path(offer.post), alert: "This post is already booked") if offer.post.booked?

    Booking.accept!(offer)
    redirect_to post_path(offer.post), notice: "Offer accepted. Your post is booked"
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => e
    message = e.is_a?(ActiveRecord::RecordInvalid) ? e.record.errors.full_messages.to_sentence : "This post is already booked"
    redirect_to post_path(offer.post), alert: message
  end
end
