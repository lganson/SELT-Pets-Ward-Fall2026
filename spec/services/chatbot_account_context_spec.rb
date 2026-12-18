# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ChatbotAccountContext" do
  let(:owner_account) { create(:account, first_name: "Chris", last_name: "Vega", role_pet_owner: "1") }
  let(:owner_profile) { owner_account.pet_owner_profile }
  let!(:milo) do
    pet = create(:pet, pet_owner_profile: owner_profile, name: "Milo", species: "Dog",
                       breed: "Golden Retriever", age: 4,
                       care_notes: "Sensitive stomach. No chicken. Loves salmon kibble.")
    create(:care_task, pet: pet, name: "Evening dinner", times_per_day: 1, duration: 15,
                       notes: "1.5 cups salmon kibble with warm water")
    pet.photo.attach(io: Rails.root.join("spec/fixtures/files/mowgli.png").open,
                     filename: "milo.png", content_type: "image/png")
    pet
  end

  let(:other_owner) { create(:account, first_name: "Other", role_pet_owner: "1") }
  let!(:stranger_pet) { create(:pet, pet_owner_profile: other_owner.pet_owner_profile, name: "SecretPet", species: "Cat") }

  let(:sitter_account) do
    acc = create(:account, first_name: "Maya", last_name: "Lin", role_caretaker: "1")
    acc.skip_current_password_check = true
    acc.avatar.attach(io: Rails.root.join("spec/fixtures/files/mowgli.jpg").open,
                      filename: "maya.jpg", content_type: "image/jpeg")
    acc
  end

  let!(:post_record) do
    post = create(:post, visibility: "public", pet_owner_profile: owner_profile,
                         title: "Weekend sitting for Milo",
                         start_date: Date.current + 3.days,
                         end_date: Date.current + 5.days,
                         quoted_price: "150", price_unit: "total",
                         pets: [ milo ])
    post.image.attach(io: Rails.root.join("spec/fixtures/files/mowgli.png").open,
                      filename: "post.png", content_type: "image/png")
    post
  end

  let!(:offer) do
    create(:offer, post: post_record, caretaker_profile: sitter_account.caretaker_profile,
                   amount: "140", message: "I would love to watch Milo this weekend!")
  end

  let(:url_helpers) { Rails.application.routes.url_helpers }

  it "includes attached and @mentioned pet details and excludes other accounts' pets" do
    ctx = ChatbotAccountContext.new(
      owner_account,
      question: "What should I feed @milo for dinner?",
      selected_pet_ids: [ milo.id, stranger_pet.id ],
      url_helpers: url_helpers
    )

    expect(ctx.context_relevant?).to be(true)
    expect(ctx.attached_pets.map { |p| p[:name] }).to eq([ "Milo" ])
    expect(ctx.system_context).to include("Milo", "Golden Retriever", "Sensitive stomach", "Evening dinner")
    expect(ctx.system_context).not_to include("SecretPet")
  end

  it "builds a rich offers_panel card with post photo, sitter avatar, profile link, and offer details" do
    ctx = ChatbotAccountContext.new(
      owner_account,
      question: "Check if I have any new offers",
      url_helpers: url_helpers
    )

    expect(ctx.system_context).to include("Weekend sitting for Milo", "Maya Lin", "$140", "I would love to watch Milo")
    offers_card = ctx.rich_cards.find { |card| card[:type] == "offers_panel" }
    expect(offers_card).to be_present
    expect(offers_card[:total_pending]).to eq(1)

    group = offers_card[:posts].first
    expect(group[:post_title]).to eq("Weekend sitting for Milo")
    expect(group[:post_url]).to eq(url_helpers.post_path(post_record))
    expect(group[:post_photo_url]).to be_present

    offer_data = group[:offers].first
    expect(offer_data[:sitter_name]).to eq("Maya Lin")
    expect(offer_data[:sitter_profile_url]).to eq(url_helpers.public_profile_path(sitter_account))
    expect(offer_data[:sitter_avatar_url]).to be_present
    expect(offer_data[:amount]).to eq("$140")
    expect(offer_data[:message]).to eq("I would love to watch Milo this weekend!")
    expect(offer_data[:status]).to eq("pending")
  end

  it "keeps a general question anonymous even when the account has pets, posts and offers" do
    ctx = ChatbotAccountContext.new(owner_account, question: "Can cats eat chocolate?", url_helpers: url_helpers)

    expect(ctx.context_relevant?).to be(false)
    expect(ctx.system_context).to eq("")
  end

  it "marks context relevant for an empty account asking about offers and returns an empty offers panel" do
    fresh_account = create(:account, first_name: "Newbie", role_pet_owner: "1")
    ctx = ChatbotAccountContext.new(
      fresh_account,
      question: "Check if I have any new offers",
      url_helpers: url_helpers
    )

    expect(ctx.context_relevant?).to be(true)
    offers_card = ctx.rich_cards.find { |card| card[:type] == "offers_panel" }
    expect(offers_card).to be_present
    expect(offers_card[:posts]).to eq([])
  end

  it "doesn't pull up bookings for a pet's daily schedule, only for questions about bookings" do
    plan = "My dog @Milo has been getting fat. Give me a weight loss plan, exercise, diet, and a daily schedule"
    ctx = ChatbotAccountContext.new(owner_account, question: plan, url_helpers: url_helpers)
    expect(ctx.rich_cards).to be_empty
    expect(PetTipsClient.plan_request?(plan)).to be(true)

    bookings = "What's on my booking schedule this week?"
    ctx = ChatbotAccountContext.new(owner_account, question: bookings, url_helpers: url_helpers)
    expect(ctx.rich_cards.map { |card| card[:type] }).to eq([ "bookings_panel" ])
    expect(PetTipsClient.plan_request?(bookings)).to be(false)
  end
end
