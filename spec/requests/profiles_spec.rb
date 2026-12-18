# frozen_string_literal: true

require "rails_helper"

# Request specs for setting up owner and sitter profiles (issue #13).
RSpec.describe "Profiles", type: :request do
  let(:sitter_params) { { caretaker_profile: { bio: "I love dogs", services_offered: "Walking", area: "Iowa City" } } }

  describe "when logged out" do
    it "redirects the profile pages to the login page" do
      get profile_path
      expect(response).to redirect_to(login_path)

      get new_owner_profile_path
      expect(response).to redirect_to(login_path)

      get new_sitter_profile_path
      expect(response).to redirect_to(login_path)
    end

    it "does not create a sitter profile" do
      expect { post sitter_profile_path, params: sitter_params }.not_to change(CaretakerProfile, :count)
      expect(response).to redirect_to(login_path)
    end
  end

  describe "owner profile" do
    let(:sitter) { create(:account, role_pet_owner: nil, role_caretaker: "1") }

    it "creates an owner profile for an account without one" do
      log_in_as(sitter)

      expect { post owner_profile_path }.to change(PetOwnerProfile, :count).by(1)
      expect(sitter.reload.pet_owner_profile).to be_present
      expect(response).to redirect_to(profile_path)
    end

    it "does not create a second owner profile" do
      owner = create(:account)
      log_in_as(owner)

      expect { post owner_profile_path }.not_to change(PetOwnerProfile, :count)
      expect(response).to redirect_to(profile_path)
      follow_redirect!
      expect(response.body).to include("You already have an owner profile")
    end
  end

  describe "sitter profile" do
    let(:owner) { create(:account) }

    it "creates a sitter profile with the bio, services and area" do
      log_in_as(owner)

      expect { post sitter_profile_path, params: sitter_params }.to change(CaretakerProfile, :count).by(1)

      profile = owner.reload.caretaker_profile
      expect(profile.bio).to eq("I love dogs")
      expect(profile.services_offered).to eq("Walking")
      expect(profile.area).to eq("Iowa City")
      expect(response).to redirect_to(profile_path)
    end

    it "does not create a second sitter profile" do
      both = create(:account, role_caretaker: "1")
      log_in_as(both)

      expect { post sitter_profile_path, params: sitter_params }.not_to change(CaretakerProfile, :count)
      follow_redirect!
      expect(response.body).to include("You already have a sitter profile")
    end
  end

  describe "GET /profile" do
    it "shows a tab for each profile the account has" do
      log_in_as(create(:account, role_caretaker: "1"))

      get profile_path

      expect(response.body).to include("Owner")
      expect(response.body).to include("Sitter")
    end

    it "shows only the profiles the account has" do
      log_in_as(create(:account, role_pet_owner: nil, role_caretaker: "1"))

      get profile_path

      expect(response.body).to include("Sitter")
      expect(response.body).not_to include("profile-card\">Owner")
    end

    it "shows the add-a-pet prompt modal instead of linking directly to new post when the owner has no pets" do
      log_in_as(create(:account))

      get profile_path

      expect(response.body).to include('id="no-pet-modal"')
      expect(response.body).to include("Oops, you don't have a pet yet")
      expect(response.body).to include("Dismiss")
      expect(response.body).to include("Add your first pet")
    end

    it "links directly to new post without the no-pet modal once the owner has a pet" do
      owner = create(:account)
      create(:pet, pet_owner_profile: owner.pet_owner_profile)
      log_in_as(owner)

      get profile_path

      expect(response.body).not_to include('id="no-pet-modal"')
      expect(response.body).to include("href=\"#{new_post_path}\"")
    end

    it "shows sitter completion progress and updates when fields are completed" do
      account = create(:account, role_pet_owner: nil, role_caretaker: "1")
      account.caretaker_profile.update!(bio: nil, services_offered: nil, area: "Iowa City")
      log_in_as(account)

      get profile_path

      expect(response.body).to include("Get ready to welcome pets")
      expect(response.body).to include("1 of 3")
      expect(response.body).to include("Iowa City")
      expect(response.body).to include("Complete your profile")
    end

    it "displays settled earnings and unified upcoming bookings across owner and sitter roles" do
      account = create(:account, role_pet_owner: "1", role_caretaker: "1")
      account.caretaker_profile.update!(bio: "Experienced", services_offered: "Walking", area: "Iowa City")
      my_pet = create(:pet, pet_owner_profile: account.pet_owner_profile, name: "Milo")
      my_post = create(:post, pet_owner_profile: account.pet_owner_profile, pets: [ my_pet ],
                              title: "Owner Stay", visibility: "public",
                              start_date: Date.current + 3.days, end_date: Date.current + 5.days)
      other_sitter = create(:account, role_pet_owner: nil, role_caretaker: "1")
      Booking.accept!(create(:offer, post: my_post, caretaker_profile: other_sitter.caretaker_profile, amount_cents: 12000))

      other_owner = create(:account, role_pet_owner: "1", role_caretaker: nil)
      other_pet = create(:pet, pet_owner_profile: other_owner.pet_owner_profile, name: "Biscuit")
      sit_post = create(:post, pet_owner_profile: other_owner.pet_owner_profile, pets: [ other_pet ],
                               title: "Sitter Stay", visibility: "public",
                               start_date: Date.current + 6.days, end_date: Date.current + 7.days)
      sit_booking = Booking.accept!(create(:offer, post: sit_post, caretaker_profile: account.caretaker_profile, amount_cents: 8500))
      sit_booking.update!(settled_at: Time.current, payment_reference: "PAY-77")

      log_in_as(account)
      get profile_path

      expect(response.body).to include("$85")
      expect(response.body).to include("Owner Stay")
      expect(response.body).to include("As owner")
      expect(response.body).to include("Sitter Stay")
      expect(response.body).to include("As sitter")
    end

    # Liam's review on !70: accepted/withdrawn offers shouldn't push older pending offers past .limit(3).
    it "keeps older pending offers visible even when three newer offers are withdrawn" do
      sitter = create(:account, role_pet_owner: nil, role_caretaker: "1")
      sitter.caretaker_profile.update!(bio: "Experienced", services_offered: "Walking", area: "Iowa City")

      owner = create(:account)
      pet = create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Milo")
      pending_post = create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ],
                                   title: "Older Pending Walk", visibility: "public")
      create(:offer, post: pending_post, caretaker_profile: sitter.caretaker_profile, created_at: 4.days.ago)

      3.times do |i|
        create(:offer, post: nil, post_title: "Deleted Post #{i}", status: "withdrawn",
                       caretaker_profile: sitter.caretaker_profile, created_at: (i + 1).hours.ago)
      end

      log_in_as(sitter)
      get profile_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Older Pending Walk")
    end
  end
end
