# frozen_string_literal: true

# Issue #43: the post's owner reviews the sitter once the booking is settled
# (POST /bookings/:booking_id/review). The Review model checks settlement and one review per booking.
class ReviewsController < ApplicationController
  before_action :require_login

  def create
    booking = Booking.includes(post: :pet_owner_profile).find_by(id: params[:booking_id])
    return redirect_to(posts_path, alert: "Booking not found", status: :see_other) unless booking

    owner_profile = booking.post.pet_owner_profile
    unless owner_profile.account_id == current_account.id
      return render plain: "Only the post's owner can review", status: :forbidden
    end

    review = Review.new(review_params.merge(booking: booking, pet_owner_profile: owner_profile))
    if review.save
      redirect_to post_path(booking.post), notice: "Review posted"
    else
      redirect_to post_path(booking.post), alert: review.errors.full_messages.to_sentence
    end
  end

  private

  def review_params
    params.require(:review).permit(:rating, :body)
  end
end
