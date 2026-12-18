# frozen_string_literal: true

require "rails_helper"

# Issue #35: an owner sets a post to public, friends only or private, and Browse, the post page,
# offers and public profiles all follow PostPolicy.
# Request specs: https://rspec.info/features/7-0/rspec-rails/request-specs/request-spec/
RSpec.describe "Post visibility", type: :request do
  let(:mowgli_mom) { create(:account, first_name: "Mowgli") }
  let(:sam_sits) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
  let(:lee_walks) { create(:account, first_name: "Lee", role_pet_owner: "0", role_caretaker: "1") }
  let(:profile) { mowgli_mom.pet_owner_profile }
  let!(:friends_post) do
    create(:post, title: "Weekend care", visibility: "friends_only", pet_owner_profile: profile,
           pets: [ create(:pet, pet_owner_profile: profile) ])
  end

  before { create(:friendship, :accepted, requester: mowgli_mom, addressee: sam_sits) }

  it "lets the owner make a post friends-only" do
    friends_post.update!(visibility: "private")
    log_in_as(mowgli_mom)

    get post_path(friends_post)
    expect(response.body).to include("Share with friends only")

    patch post_path(friends_post), params: { post: { visibility: "friends_only" } }
    expect(friends_post.reload.visibility).to eq("friends_only")

    follow_redirect!
    expect(response.body).to include("Friends only")
  end

  it "lists a friends-only post on Browse only for friends" do
    log_in_as(sam_sits)
    get browse_path
    expect(response.body).to include("Weekend care")

    log_in_as(lee_walks)
    get browse_path
    expect(response.body).not_to include("Weekend care")
  end

  # change matcher: https://rspec.info/features/3-13/rspec-expectations/built-in-matchers/change/
  it "lets a friend make an offer, but not a stranger" do
    log_in_as(sam_sits)
    expect {
      post post_offers_path(friends_post), params: { offer: { message: "Happy to help!", amount: "100" } }
    }.to change(Offer, :count).by(1)

    log_in_as(lee_walks)
    expect {
      post post_offers_path(friends_post), params: { offer: { message: "Hi", amount: "100" } }
    }.not_to change(Offer, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "lists a friends-only post on the owner's profile only for friends" do
    log_in_as(sam_sits)
    get public_profile_path(mowgli_mom)
    expect(response.body).to include("Weekend care")

    log_in_as(lee_walks)
    get public_profile_path(mowgli_mom)
    expect(response.body).not_to include("Weekend care")
  end
end
