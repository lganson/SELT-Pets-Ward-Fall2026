# frozen_string_literal: true

# Issue #42: the post's owner settles a finished booking (POST /bookings/:booking_id/payment).
# Payment goes through SimulatedPaymentGateway only; no real money moves (Req 9d).
class PaymentsController < ApplicationController
  before_action :require_login

  def create
    booking = Booking.includes(post: :pet_owner_profile).find_by(id: params[:booking_id])
    return redirect_to(posts_path, alert: "Booking not found", status: :see_other) unless booking
    unless booking.post.pet_owner_profile.account_id == current_account.id
      return render plain: "Only the post's owner can settle payment", status: :forbidden
    end

    if booking.settle
      redirect_to post_path(booking.post), notice: "Payment settled"
    else
      redirect_to post_path(booking.post), alert: booking.errors.full_messages.to_sentence
    end
  end
end
