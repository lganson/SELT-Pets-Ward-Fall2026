# frozen_string_literal: true

require "rails_helper"

# Issue #42: the owner settles a finished booking from the post page (POST /bookings/:booking_id/payment).
RSpec.describe "Payments", type: :request do
  let(:owner) { create(:account, first_name: "Mowgli") }
  let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
  let(:stranger) { create(:account, first_name: "Lee", role_pet_owner: "0", role_caretaker: "1") }
  let(:booked_post) do
    create(:post, title: "Weekend care", visibility: "public", pet_owner_profile: owner.pet_owner_profile,
                  pets: [ create(:pet, pet_owner_profile: owner.pet_owner_profile) ])
  end
  let!(:booking) do
    Booking.accept!(create(:offer, post: booked_post, caretaker_profile: sitter.caretaker_profile, amount: "100"))
  end

  before { travel_to(booked_post.end_date + 1) }

  it "redirects logged-out visitors to the login page" do
    post booking_payment_path(booking)

    expect(response).to redirect_to(login_path)
    expect(booking.reload).not_to be_settled
  end

  describe "as the post's owner" do
    before { log_in_as(owner) }

    it "shows a Settle payment button on the booked post" do
      get post_path(booked_post)

      expect(response.body).to include("Settle payment")
    end

    it "settles a finished booking and shows the result" do
      post booking_payment_path(booking)

      expect(response).to redirect_to(post_path(booked_post))
      follow_redirect!
      expect(response.body).to include("Payment settled", "Settled: $100", "SIM-PAY-")
      expect(response.body).not_to include(">Settle payment<")
      expect(booking.reload).to be_settled
    end

    it "explains why a booking can't be settled yet" do
      travel_to(booked_post.end_date - 1)
      post booking_payment_path(booking)

      expect(response).to redirect_to(post_path(booked_post))
      follow_redirect!
      expect(response.body).to include("You can settle from the stay&#39;s last day")
      expect(booking.reload).not_to be_settled
    end

    # Issue #157: the button only shows once settling is allowed.
    it "hides Settle payment before the stay's last day" do
      travel_to(booked_post.end_date - 1)
      get post_path(booked_post)

      expect(response.body).not_to include("Settle payment")
      expect(response.body).to include("You can settle from the stay's last day")
    end

    it "shows Settle payment on the stay's last day" do
      travel_to(booked_post.end_date)
      get post_path(booked_post)

      expect(response.body).to include("Settle payment")
    end

    it "shows no button for a booking without an agreed price" do
      booking.update_column(:agreed_price_cents, nil)
      get post_path(booked_post)

      expect(response.body).not_to include("Settle payment")
    end

    it "goes back to My Posts with Booking not found for a booking that doesn't exist" do
      post booking_payment_path(booking_id: 0)

      expect(response).to redirect_to(posts_path)
      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response.body).to include("Booking not found")
    end
  end

  describe "as the booked sitter" do
    before { log_in_as(sitter) }

    it "cannot settle, but sees the settled status" do
      post booking_payment_path(booking)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Only the post's owner can settle payment")
      expect(booking.reload).not_to be_settled

      booking.settle
      get post_path(booked_post)
      expect(response.body).to include("Settled: $100", booking.payment_reference)
      expect(response.body).not_to include("Settle payment")
    end
  end

  describe "as another user" do
    before { log_in_as(stranger) }

    it "cannot settle someone else's booking or see its payment" do
      post booking_payment_path(booking)
      expect(response).to have_http_status(:forbidden)
      expect(booking.reload).not_to be_settled

      booking.settle
      get post_path(booked_post)
      expect(response.body).not_to include("Settled: $100")
      expect(response.body).not_to include(booking.payment_reference)
    end
  end
end
