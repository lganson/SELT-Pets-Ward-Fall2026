# frozen_string_literal: true

require "rails_helper"

RSpec.describe "System-wide clickable user profile links", type: :request do
  let(:owner) { create(:account, first_name: "Alice", last_name: "Owner", role_pet_owner: "1") }
  let(:sitter) { create(:account, first_name: "Ben", last_name: "Sitter", role_caretaker: "1") }
  let(:commenter) { create(:account, first_name: "Cara", last_name: "Commenter", role_pet_owner: "1") }
  let!(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Biscuit", species: "Dog") }
  let!(:post_record) do
    create(:post, visibility: "public", pet_owner_profile: owner.pet_owner_profile,
                  title: "Weekend sit for Biscuit", pets: [ pet ])
  end

  it "links comment authors and offer sitters on the post page to their public profiles" do
    create(:comment, post: post_record, account: commenter, body: "Biscuit is adorable!")
    create(:offer, post: post_record, caretaker_profile: sitter.caretaker_profile, amount: "80", message: "Happy to help!")

    log_in_as(owner)
    get post_path(post_record)

    doc = Nokogiri::HTML(response.body)
    expect(doc.css("a[href='#{public_profile_path(owner)}']")).to be_present
    expect(doc.css("#post-comments a[href='#{public_profile_path(commenter)}']")).to be_present
    expect(doc.css("#post-offers a[href='#{public_profile_path(sitter)}']").size).to be >= 2
  end

  it "links post owners on My Offers and counterparties on My Bookings and My Posts" do
    offer = create(:offer, post: post_record, caretaker_profile: sitter.caretaker_profile, amount: "90")

    log_in_as(sitter)
    get offers_path
    expect(Nokogiri::HTML(response.body).css("a[href='#{public_profile_path(owner)}']")).to be_present

    booking = Booking.accept!(offer)
    booking.update!(settled_at: Time.current, payment_reference: "PAY-123")
    create(:review, booking: booking, rating: 5, body: "Ben was wonderful with Biscuit!")

    get bookings_path
    expect(Nokogiri::HTML(response.body).css("a[href='#{public_profile_path(owner)}']")).to be_present

    log_in_as(owner)
    get posts_path
    expect(Nokogiri::HTML(response.body).css("a[href='#{public_profile_path(sitter)}']")).to be_present

    get public_profile_path(sitter)
    expect(Nokogiri::HTML(response.body).css(".host-reviews a[href='#{public_profile_path(owner)}']")).to be_present
  end

  it "links pet sharers and co-managers on My Pets and Pet detail pages" do
    create(:pet_collaboration, pet: pet, account: commenter, status: "pending")

    log_in_as(commenter)
    get pets_path
    expect(Nokogiri::HTML(response.body).css(".pets-share-banner a[href='#{public_profile_path(owner)}']")).to be_present

    log_in_as(owner)
    get pet_path(pet)
    expect(Nokogiri::HTML(response.body).css(".pet-sharing a[href='#{public_profile_path(commenter)}']")).to be_present
  end
end
