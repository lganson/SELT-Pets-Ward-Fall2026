# frozen_string_literal: true

require "rails_helper"

# Issue #35: one rule for who sees a post. Each example checks show? (the post page) and
# Scope (Browse and profiles) so every page agrees.
# Pundit policies are plain Ruby objects, so they're tested by calling them directly:
# https://github.com/varvet/pundit#rspec
RSpec.describe PostPolicy do
  let(:mowgli_mom) { create(:account, first_name: "Mowgli") }
  let(:sam_sits) { create(:account, first_name: "Sam") }
  let(:lee_walks) { create(:account, first_name: "Lee") }

  def post_with(visibility)
    profile = mowgli_mom.pet_owner_profile
    create(:post, visibility: visibility, pet_owner_profile: profile, pets: [ create(:pet, pet_owner_profile: profile) ])
  end

  def visible?(account, post)
    described_class.new(account, post).show?
  end

  def listed_for(account)
    described_class::Scope.new(account, Post.all).resolve
  end

  it "public is visible to all" do
    post = post_with("public")

    expect([ mowgli_mom, sam_sits, lee_walks ].map { |account| visible?(account, post) }).to all(be(true))
    expect(listed_for(lee_walks)).to include(post)
    expect(visible?(nil, post)).to be(false)
    expect(described_class::Scope.new(nil, Post.all).resolve).to be_empty
  end

  it "friends-only is visible to friends" do
    post = post_with("friends_only")
    create(:friendship, :accepted, requester: sam_sits, addressee: mowgli_mom)
    create(:friendship, :pending, requester: mowgli_mom, addressee: lee_walks)

    expect(visible?(sam_sits, post)).to be(true)
    expect(visible?(mowgli_mom, post)).to be(true)
    # A pending request isn't a friendship yet.
    expect(visible?(lee_walks, post)).to be(false)
    expect(listed_for(sam_sits)).to include(post)
    expect(listed_for(lee_walks)).not_to include(post)
  end

  it "private is visible only to the owner" do
    post = post_with("private")
    create(:friendship, :accepted, requester: sam_sits, addressee: mowgli_mom)

    expect(visible?(mowgli_mom, post)).to be(true)
    expect(visible?(sam_sits, post)).to be(false)
    expect(listed_for(mowgli_mom)).to include(post)
    expect(listed_for(sam_sits)).not_to include(post)
  end

  it "the booked sitter keeps access" do
    post = post_with("public")
    sitter = create(:caretaker_profile, account: lee_walks)
    Booking.accept!(create(:offer, post: post, caretaker_profile: sitter))
    post.update!(visibility: "friends_only")

    expect(visible?(lee_walks, post)).to be(true)
    expect(listed_for(lee_walks)).to include(post)
    expect(visible?(sam_sits, post)).to be(false)
  end

  it "search results go through the visibility scope" do
    profile = mowgli_mom.pet_owner_profile
    pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")
    public_post = create(:post, visibility: "public", title: "Cat sitting public",
                                pet_owner_profile: profile, pets: [ pet ])
    friends_post = create(:post, visibility: "friends_only", title: "Cat sitting friends",
                                 pet_owner_profile: profile, pets: [ pet ])
    create(:friendship, :accepted, requester: sam_sits, addressee: mowgli_mom)

    results_for_stranger = described_class::Scope.new(lee_walks, Post.open.search("cat")).resolve
    results_for_friend = described_class::Scope.new(sam_sits, Post.open.search("cat")).resolve

    expect(results_for_stranger).to include(public_post)
    expect(results_for_stranger).not_to include(friends_post)
    expect(results_for_friend).to include(public_post, friends_post)
  end
end
