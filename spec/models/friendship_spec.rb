# frozen_string_literal: true

require "rails_helper"

# Issue #33: friend requests between two accounts.
RSpec.describe Friendship, type: :model do
  let(:mowgli_mom) { create(:account, first_name: "Mowgli") }
  let(:sam_sits) { create(:account, first_name: "Sam") }

  it "cannot friend yourself" do
    friendship = build(:friendship, requester: mowgli_mom, addressee: mowgli_mom)

    expect(friendship).not_to be_valid
    expect(friendship.errors[:base]).to include("You can't friend yourself")

    expect { friendship.save!(validate: false) }
      .to raise_error(ActiveRecord::StatementInvalid, /friendships_not_self/)
  end

  it "one request per pair" do
    create(:friendship, requester: mowgli_mom, addressee: sam_sits)

    expect(build(:friendship, requester: mowgli_mom, addressee: sam_sits)).not_to be_valid
    reverse = build(:friendship, requester: sam_sits, addressee: mowgli_mom)
    expect(reverse).not_to be_valid
    expect(reverse.errors[:base]).to include("You already have a friend request with this person")
    # The unique index covers both directions so the db refuses it too.
    expect { reverse.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
  it "accepted friendship works both ways" do
    friendship = create(:friendship, requester: mowgli_mom, addressee: sam_sits)
    expect(mowgli_mom.friends_with?(sam_sits)).to be(false)
    expect(sam_sits.friends).to be_empty
    friendship.accept!
    expect(mowgli_mom.friends).to contain_exactly(sam_sits)
    expect(sam_sits.friends).to contain_exactly(mowgli_mom)
    expect(mowgli_mom.friends_with?(sam_sits)).to be(true)
    expect(sam_sits.friends_with?(mowgli_mom)).to be(true)
  end
  it "either side can unfriend" do
    create(:friendship, :accepted, requester: mowgli_mom, addressee: sam_sits)
    mowgli_mom.unfriend(sam_sits)
    expect(mowgli_mom.friends_with?(sam_sits)).to be(false)
    create(:friendship, :accepted, requester: mowgli_mom, addressee: sam_sits)
    sam_sits.unfriend(mowgli_mom)
    expect(sam_sits.friends_with?(mowgli_mom)).to be(false)
    expect(described_class.count).to eq(0)
  end
  it "only allows pending or accepted" do
    friendship = create(:friendship, requester: mowgli_mom, addressee: sam_sits)
    expect(build(:friendship, status: "blocked")).not_to be_valid
    expect { friendship.update_column(:status, "blocked") }
      .to raise_error(ActiveRecord::StatementInvalid, /friendships_status_in_list/)
  end
  it "goes away with either account" do
    create(:friendship, :accepted, requester: mowgli_mom, addressee: sam_sits)
    expect { sam_sits.destroy }.to change(described_class, :count).by(-1)
  end
end
