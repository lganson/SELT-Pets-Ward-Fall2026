# frozen_string_literal: true

require "rails_helper"

# Issue #43: the owner reviews the sitter on a settled booking (POST /bookings/:booking_id/review),
# and ratings show on the sitter's public profile and on later offers.
RSpec.describe "Reviews", type: :request do
  let(:owner) { create(:account, first_name: "Mowgli") }
  let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
  let(:stranger) { create(:account, first_name: "Lee", role_pet_owner: "0", role_caretaker: "1") }
  let(:booked_post) do
    create(:post, title: "Weekend care", visibility: "public", pet_owner_profile: owner.pet_owner_profile,
                  pets: [ create(:pet, pet_owner_profile: owner.pet_owner_profile) ])
  end
  let(:offer) { create(:offer, post: booked_post, caretaker_profile: sitter.caretaker_profile) }
  let!(:booking) { create(:booking, :settled, offer: offer) }
  let(:review_params) { { review: { rating: "5", body: "Great with Mowgli" } } }

  it "redirects logged-out visitors to the login page" do
    post booking_review_path(booking), params: review_params

    expect(response).to redirect_to(login_path)
    expect(Review.count).to eq(0)
  end

  describe "as the post's owner" do
    before { log_in_as(owner) }

    it "shows a review form on a settled booking" do
      get post_path(booked_post)

      expect(response.body).to include("Review Sam", "Post review")
    end

    it "posts a review and shows it instead of the form" do
      post booking_review_path(booking), params: review_params

      expect(response).to redirect_to(post_path(booked_post))
      follow_redirect!
      expect(response.body).to include("Review posted", "Review for Sam", "5 stars", "Great with Mowgli")
      expect(response.body).not_to include("Post review")
      expect(booking.reload.review).to have_attributes(rating: 5, pet_owner_profile: owner.pet_owner_profile)
    end

    it "explains a review that isn't valid" do
      post booking_review_path(booking), params: { review: { rating: "5", body: "" } }

      expect(response).to redirect_to(post_path(booked_post))
      follow_redirect!
      expect(response.body).to include("Review can&#39;t be blank")
      expect(Review.count).to eq(0)
    end

    it "explains that an unsettled booking can't be reviewed yet" do
      booking.update_columns(settled_at: nil, payment_reference: nil)

      get post_path(booked_post)
      expect(response.body).to include("You can review once payment is settled")
      expect(response.body).not_to include("Post review")

      post booking_review_path(booking), params: review_params
      follow_redirect!
      expect(response.body).to include("You can review once payment is settled")
      expect(Review.count).to eq(0)
    end

    it "can review a booking only once" do
      create(:review, booking: booking, body: "First")
      post booking_review_path(booking), params: review_params

      follow_redirect!
      expect(response.body).to include("already has a review")
      expect(Review.count).to eq(1)
    end

    it "goes back to My Posts with Booking not found for a booking that doesn't exist" do
      post booking_review_path(booking_id: 0), params: review_params

      expect(response).to redirect_to(posts_path)
      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response.body).to include("Booking not found")
    end
  end

  describe "as the booked sitter" do
    before { log_in_as(sitter) }

    it "cannot review, but sees the owner's review" do
      post booking_review_path(booking), params: review_params
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Only the post's owner can review")
      expect(Review.count).to eq(0)

      create(:review, booking: booking)
      get post_path(booked_post)
      expect(response.body).to include("Great with Mowgli")
      expect(response.body).not_to include("Post review")
    end
  end

  describe "as another user" do
    before { log_in_as(stranger) }

    it "cannot review someone else's booking or see the review on the post" do
      post booking_review_path(booking), params: review_params
      expect(response).to have_http_status(:forbidden)
      expect(Review.count).to eq(0)

      create(:review, booking: booking)
      get post_path(booked_post)
      expect(response.body).not_to include("Great with Mowgli")
    end
  end

  describe "showing ratings" do
    before do
      create(:review, booking: booking, rating: 5, body: "Great with Mowgli")
      log_in_as(owner)
    end

    it "shows the rating and reviews on the sitter's public profile" do
      get public_profile_path(sitter)

      expect(response.body).to include("5 stars (1 review)", "Great with Mowgli")
    end

    it "shows the sitter's rating on offers for a later post, linked to their profile" do
      later_post = create(:post, title: "Holiday care", visibility: "public", pet_owner_profile: owner.pet_owner_profile,
                                 pets: [ create(:pet, pet_owner_profile: owner.pet_owner_profile) ])
      create(:offer, post: later_post, caretaker_profile: sitter.caretaker_profile)

      get post_path(later_post)

      expect(response.body).to include("5 stars (1 review)", public_profile_path(sitter))
    end

    it "shows no rating for a sitter without reviews" do
      get public_profile_path(stranger)

      expect(response.body).not_to include("stars")
      expect(response.body).to include("No reviews yet")
    end
  end
end
