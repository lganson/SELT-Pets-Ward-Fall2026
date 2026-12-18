# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Bookings", type: :request do
  let(:owner) { create(:account, first_name: "Alice") }
  let(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Bella") }

  describe "GET /bookings" do
    it "redirects unauthenticated visitors to login" do
      get "/bookings"
      expect(response).to redirect_to(login_path)
    end

    context "when logged in with no bookings" do
      before { log_in_as(owner) }

      it "renders the My Bookings page with an empty message" do
        get "/bookings"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("My Bookings")
        expect(response.body).to include("You have no active bookings yet.")
      end
    end

    context "when logged in with active bookings as an owner" do
      let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
      let(:post_record) do
        create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ], visibility: "public", title: "Weekend Pet Sitting")
      end
      let(:offer) { create(:offer, post: post_record, caretaker_profile: sitter.caretaker_profile) }

      before do
        Booking.accept!(offer)
        log_in_as(owner)
      end

      it "renders active booking cards with post title, sitter name, pet name, and booked badge" do
        get "/bookings"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Weekend Pet Sitting")
        expect(response.body).to include("Sam")
        expect(response.body).to include("Bella")
        expect(response.body).to include("Booked")
      end

      it "displays bookings in descending order of creation" do
        post2 = create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ], visibility: "public", title: "Newer Booking")
        offer2 = create(:offer, post: post2, caretaker_profile: sitter.caretaker_profile)
        Booking.accept!(offer2)

        get "/bookings"
        expect(response.body.index("Newer Booking")).to be < response.body.index("Weekend Pet Sitting")
      end
    end

    context "when logged in with active bookings as a sitter" do
      let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
      let(:post_record) do
        create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ], visibility: "public", title: "Cat Sitting Care")
      end
      let(:offer) { create(:offer, post: post_record, caretaker_profile: sitter.caretaker_profile) }

      before do
        Booking.accept!(offer)
        log_in_as(sitter)
      end

      it "renders active sitting booking cards with post title, owner name, and booked badge" do
        get "/bookings"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Cat Sitting Care")
        expect(response.body).to include("Alice")
        expect(response.body).to include("Booked")
      end
    end
  end
end
