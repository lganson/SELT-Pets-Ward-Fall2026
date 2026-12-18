# frozen_string_literal: true

require "rails_helper"

# Issue #33: the Friends page, and sending, accepting and removing friend requests.
RSpec.describe "Friendships", type: :request do
  let(:mowgli_mom) { create(:account, first_name: "Mowgli") }
  let(:sam_sits) { create(:account, first_name: "Sam") }
  let(:lee_walks) { create(:account, first_name: "Lee") }

  it "redirects to login when logged out" do
    get friendships_path
    expect(response).to redirect_to(login_path)

    post friendships_path, params: { addressee_id: sam_sits.id }
    expect(response).to redirect_to(login_path)
  end

  describe "when logged in" do
    before { log_in_as(mowgli_mom) }

    it "sends a friend request from a profile" do
      expect {
        post friendships_path, params: { addressee_id: sam_sits.id }
      }.to change(Friendship, :count).by(1)

      expect(response).to redirect_to(public_profile_path(sam_sits))
      expect(Friendship.last).to have_attributes(requester: mowgli_mom, addressee: sam_sits, status: "pending")
    end

    it "shows Request sent on their profile once a request is pending" do
      create(:friendship, requester: mowgli_mom, addressee: sam_sits)

      get public_profile_path(sam_sits)

      expect(response.body).to include("Request sent")
      expect(response.body).not_to include("Add friend")
    end

    it "refuses a second request to the same person" do
      create(:friendship, requester: sam_sits, addressee: mowgli_mom)

      expect {
        post friendships_path, params: { addressee_id: sam_sits.id }
      }.not_to change(Friendship, :count)
      expect(flash[:alert]).to include("already have a friend request")
    end

    it "only the addressee can accept" do
      sent = create(:friendship, requester: mowgli_mom, addressee: sam_sits)
      received = create(:friendship, requester: lee_walks, addressee: mowgli_mom)

      patch friendship_path(sent)
      expect(sent.reload.status).to eq("pending")

      patch friendship_path(received)
      expect(received.reload.status).to eq("accepted")
      expect(response).to redirect_to(friendships_path)
    end

    it "can't remove someone else's friendship" do
      others = create(:friendship, :accepted, requester: sam_sits, addressee: lee_walks)

      expect { delete friendship_path(others) }.not_to change(Friendship, :count)
      expect(response).to have_http_status(:see_other)
    end

    it "removes a friend" do
      friendship = create(:friendship, :accepted, requester: sam_sits, addressee: mowgli_mom)

      expect { delete friendship_path(friendship) }.to change(Friendship, :count).by(-1)
      expect(response).to redirect_to(friendships_path)
      expect(response).to have_http_status(:see_other)
    end

    it "declines a friend request" do
      received = create(:friendship, requester: sam_sits, addressee: mowgli_mom)

      expect { delete friendship_path(received) }.to change(Friendship, :count).by(-1)
      expect(response).to redirect_to(friendships_path)
      expect(flash[:notice]).to eq("Friend request removed")
    end

    it "goes back to their profile after removing a friend there" do
      friendship = create(:friendship, :accepted, requester: mowgli_mom, addressee: sam_sits)

      delete friendship_path(friendship, from: "profile")

      expect(response).to redirect_to(public_profile_path(sam_sits))
      expect(flash[:notice]).to eq("Friend removed")
    end

    it "says when the person isn't found" do
      expect {
        post friendships_path, params: { addressee_id: 0 }
      }.not_to change(Friendship, :count)
      expect(response).to redirect_to(friendships_path)
      expect(flash[:alert]).to eq("That person wasn't found")
    end
  end
end
