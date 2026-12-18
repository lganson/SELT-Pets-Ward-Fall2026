# frozen_string_literal: true

require "rails_helper"

# Issue #36: Control who can comment on a post (everyone, friends_only, off).
RSpec.describe CommentPolicy do
  let(:owner) { create(:account, first_name: "mowgli_mom") }
  let(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile) }
  let(:friend) { create(:account, first_name: "sam_sits") }
  let(:stranger) { create(:account, first_name: "lee_walks") }
  let(:pending_user) { create(:account, first_name: "pending_user") }

  before do
    create(:friendship, :accepted, requester: owner, addressee: friend)
    create(:friendship, :pending, requester: pending_user, addressee: owner)
  end

  it "respects everyone, friends only and off" do
    everyone_post = create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ],
                                  visibility: "public", comment_permission: "everyone")
    friends_post = create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ],
                                 visibility: "public", comment_permission: "friends_only")
    off_post = create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ],
                             visibility: "public", comment_permission: "off")

    expect(described_class.new(owner, everyone_post).create?).to be(true)
    expect(described_class.new(friend, everyone_post).create?).to be(true)
    expect(described_class.new(stranger, everyone_post).create?).to be(true)
    expect(described_class.new(nil, everyone_post).create?).to be(false)

    expect(described_class.new(owner, friends_post).create?).to be(true)
    expect(described_class.new(friend, friends_post).create?).to be(true)
    expect(described_class.new(pending_user, friends_post).create?).to be(false)
    expect(described_class.new(stranger, friends_post).create?).to be(false)
    expect(described_class.new(nil, friends_post).create?).to be(false)

    expect(described_class.new(owner, off_post).create?).to be(false)
    expect(described_class.new(friend, off_post).create?).to be(false)
    expect(described_class.new(stranger, off_post).create?).to be(false)
    expect(described_class.new(nil, off_post).create?).to be(false)
  end

  describe "server-side enforcement", type: :request do
    it "a non-friend's comment is rejected server side when comments are friends only" do
      friends_post = create(:post, pet_owner_profile: owner.pet_owner_profile, pets: [ pet ],
                                   visibility: "public", comment_permission: "friends_only")

      post login_path, params: { email: stranger.email, password: "SecurePassword123!" }

      expect do
        post post_comments_path(friends_post), params: { comment: { body: "Can I comment?" } }
      end.not_to change(Comment, :count)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Only the owner's friends can comment")
    end
  end
end
