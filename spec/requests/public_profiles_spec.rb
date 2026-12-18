# frozen_string_literal: true

require "rails_helper"

# Request specs for the public profile page (issue #16): other users see a person's
# name and profiles, plus only the personal details that person made public.
RSpec.describe "Public profiles", type: :request do
  let(:owner) do
    create(:account, first_name: "Mowgli", last_name: "Mom", role_caretaker: "1",
                     email: "mowgli_mom@example.com", phone_number: "555-0100", address: "123 Main St")
  end
  let(:viewer) { create(:account, first_name: "Sam") }

  it "redirects logged-out visitors to the login page" do
    get public_profile_path(owner)

    expect(response).to redirect_to(login_path)
  end

  describe "when logged in as another user" do
    before { log_in_as(viewer) }

    it "shows the person's name and profiles" do
      get public_profile_path(owner)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Mowgli Mom")
      expect(response.body).to include("Pet Owner")
      expect(response.body).to include("Pet Caretaker")
    end

    it "hides details that are private" do
      get public_profile_path(owner)

      expect(response.body).not_to include("555-0100")
      expect(response.body).not_to include("123 Main St")
      expect(response.body).not_to include("mowgli_mom@example.com")
    end

    it "shows only the details set to public" do
      owner.update!(phone_privacy: "public", email_privacy: "public", current_password: "SecurePassword123!")

      get public_profile_path(owner)

      expect(response.body).to include("555-0100")
      expect(response.body).to include("mowgli_mom@example.com")
      expect(response.body).not_to include("123 Main St")
    end

    it "has no way to edit someone else's account" do
      get public_profile_path(owner)

      expect(response.body).not_to include("Edit Profile")
      expect(response.body).not_to include(edit_account_path(owner))
    end

    it "returns not found for an account that doesn't exist" do
      get public_profile_path(id: 0)

      expect(response).to have_http_status(:not_found)
    end

    it "shows the owner profile with pets and published posts" do
      pet = create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Baloo", species: "Dog")
      create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ],
             title: "Weekend care", visibility: "public")
      create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ],
             title: "Secret draft", visibility: "private")

      get public_profile_path(owner)
      expect(response.body).to include("Baloo")
      expect(response.body).to include("Weekend care")
      expect(response.body).not_to include("Secret draft")
    end

    it "shows the sitter profile with the services offered" do
      owner.caretaker_profile.update!(bio: "Dog walker for 5 years",
                                      services_offered: "Walking, Feeding",
                                      area: "Coralville")

      get public_profile_path(owner)
      expect(response.body).to include("Dog walker for 5 years")
      expect(response.body).to include("Walking, Feeding")
      expect(response.body).to include("Coralville")
    end

    it "hides private details from other users, even when the profile is public" do
      owner.update!(privacy_level: "public", current_password: "SecurePassword123!")
      get public_profile_path(owner)
      expect(response.body).not_to include("555-0100")
      expect(response.body).not_to include("123 Main St")
      expect(response.body).not_to include("mowgli_mom@example.com")
    end

    it "shows a sitter-only account without an owner section" do
      sitter = create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1")
      get public_profile_path(sitter)
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Pet Owner")
    end

    # Issue #156: the email follows its own setting on a public account, and friends see friends-only details.
    it "a private email isn't rendered on a public account's profile" do
      owner.update!(privacy_level: "public", email_privacy: "private", phone_privacy: "public",
                    current_password: "SecurePassword123!")

      get public_profile_path(owner)

      expect(response.body).to include("555-0100")
      expect(response.body).not_to include("mowgli_mom@example.com")
    end

    it "shows a friends-only email to a friend but not to anyone else" do
      owner.update!(email_privacy: "friends_only", current_password: "SecurePassword123!")
      create(:friendship, :accepted, requester: viewer, addressee: owner)

      get public_profile_path(owner)
      expect(response.body).to include("mowgli_mom@example.com")

      log_in_as(create(:account, first_name: "Pat"))
      get public_profile_path(owner)
      expect(response.body).not_to include("mowgli_mom@example.com")
    end
  end

  it "shows the owner all of their own details" do
    log_in_as(owner)

    get public_profile_path(owner)

    expect(response.body).to include("555-0100")
    expect(response.body).to include("123 Main St")
  end

  it "links to my public profile from My Account" do
    log_in_as(owner)

    get account_path

    expect(response.body).to include(public_profile_path(owner))
  end

  # Issue #196 (Liam's review on !70): show user avatar in the public profile header.
  it "renders the user's persisted profile photo in the header when attached" do
    owner.skip_current_password_check = true
    owner.avatar.attach(
      io: File.open(Rails.root.join("spec/fixtures/files/mowgli.jpg")),
      filename: "mowgli.jpg",
      content_type: "image/jpeg"
    )
    owner.save!

    log_in_as(viewer)
    get public_profile_path(owner)

    expect(response).to have_http_status(:ok)
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css(".account-avatar img.account-avatar__img")).to be_present
  end

  describe "friend button and mutual friends" do
    before { log_in_as(viewer) }

    def befriend(one, other)
      create(:friendship, :accepted, requester: one, addressee: other)
    end

    it "shows Friends with Remove friend tucked in its menu once you're friends" do
      friendship = befriend(viewer, owner)

      get public_profile_path(owner)

      doc = Nokogiri::HTML(response.body)
      menu = doc.at_css("#friend-actions .friend-menu")
      expect(menu.at_css("button[aria-haspopup]").text).to include("Friends")
      remove_form = menu.at_css(".pf-menu__popover form[action='#{friendship_path(friendship, from: 'profile')}']")
      expect(remove_form.text).to include("Remove friend")
    end

    it "names up to two mutual friends and lists the rest behind +N more" do
      befriend(viewer, owner)
      mutuals = %w[Ava Ben Cleo Dev].map { |name| create(:account, first_name: name) }
      mutuals.each do |friend|
        befriend(viewer, friend)
        befriend(friend, owner)
      end

      get public_profile_path(owner)

      doc = Nokogiri::HTML(response.body)
      line = doc.at_css(".mutual-friends__text")
      expect(line.text.squish).to eq("Friends with Ava, Ben +2 more")
      listed = doc.css(".mutual-list a").map { |link| link["href"] }
      expect(listed).to eq(mutuals.map { |friend| public_profile_path(friend) })
    end

    it "joins two mutual friends with and, without a +N more" do
      %w[Ava Ben].each do |name|
        friend = create(:account, first_name: name)
        befriend(viewer, friend)
        befriend(friend, owner)
      end

      get public_profile_path(owner)

      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css(".mutual-friends__text").text.squish).to eq("Friends with Ava and Ben")
      expect(doc.at_css(".mutual-friends__more")).to be_nil
    end

    it "shows no mutual friends line when there are none" do
      get public_profile_path(owner)

      expect(Nokogiri::HTML(response.body).at_css(".mutual-friends")).to be_nil
    end
  end
end
