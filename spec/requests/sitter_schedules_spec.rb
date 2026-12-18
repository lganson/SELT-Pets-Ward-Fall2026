# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SitterSchedules", type: :request do
  let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
  let(:other_sitter) { create(:account, first_name: "Lee", role_pet_owner: "0", role_caretaker: "1") }
  let(:owner_only) { create(:account, first_name: "Pat", role_pet_owner: "1", role_caretaker: "0") }

  let(:owner) { create(:account, first_name: "MowgliMom", role_pet_owner: "1", role_caretaker: "0") }
  let(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli") }

  def create_booking_for(sitter_user, title:, start_date:, end_date:)
    post = create(:post,
                  pet_owner_profile: owner.pet_owner_profile,
                  pets: [ pet ],
                  title: title,
                  start_date: start_date,
                  end_date: end_date,
                  visibility: "public")
    offer = create(:offer, post: post, caretaker_profile: sitter_user.caretaker_profile)
    Booking.accept!(offer)
    post.reload
  end

  describe "when logged out" do
    it "redirects to the login page" do
      get sitter_schedule_path
      expect(response).to redirect_to(login_path)
    end
  end

  describe "when logged in without a sitter profile" do
    before { log_in_as(owner_only) }

    it "redirects to the account page with an alert" do
      get sitter_schedule_path
      expect(response).to redirect_to(account_path)
      follow_redirect!
      expect(response.body).to include("Set up a sitter profile to view your schedule")
    end

    it "hides the My Schedule link in the header navigation" do
      get account_path
      expect(response.body).not_to include("My Schedule")
    end
  end

  describe "when logged in as a sitter with no bookings" do
    before { log_in_as(sitter) }

    it "shows the My Schedule link in the header navigation" do
      get account_path
      expect(response.body).to include("My Schedule")
    end

    it "renders the schedule page with empty state message" do
      get sitter_schedule_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("My Sitter Schedule")
      expect(response.body).to include("You have no scheduled care bookings yet")
    end
  end

  describe "when logged in as a sitter with accepted bookings" do
    let(:month_one) { (Date.current + 1.month).beginning_of_month }
    let(:month_two) { (month_one + 1.month).beginning_of_month }
    let(:overlap_day) { month_one + 20 }

    before do
      create_booking_for(sitter, title: "Weekend care", start_date: month_one + 19, end_date: overlap_day)
      create_booking_for(sitter, title: "Cat sitting", start_date: overlap_day, end_date: month_one + 21)
      create_booking_for(other_sitter, title: "Secret other booking", start_date: overlap_day, end_date: month_one + 21)
      log_in_as(sitter)
    end

    it "shows the care calendar with upcoming bookings and distinct theme styling" do
      get sitter_schedule_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("My Sitter Schedule")
      expect(response.body).to include("Weekend care")
      expect(response.body).to include("Cat sitting")
      expect(response.body).to include(month_one.strftime("%B"), overlap_day.day.to_s)
      expect(response.body).to include(overlap_day.iso8601)
      expect(response.body).to include("booking-theme-")
    end

    it "never displays bookings belonging to other sitters (IDOR protection)" do
      get sitter_schedule_path
      expect(response.body).not_to include("Secret other booking")
    end

    it "filters bookings when month parameter is supplied" do
      create_booking_for(sitter, title: "Next month care", start_date: month_two + 14, end_date: month_two + 15)

      get sitter_schedule_path(month: month_two.strftime("%Y-%m"))
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Next month care")
      expect(response.body).not_to include("Weekend care")
    end
  end
end
