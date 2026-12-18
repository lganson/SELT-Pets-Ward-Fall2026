# frozen_string_literal: true

# Issue #33: the Friends page (GET /friends), sending a friend request from someone's profile
# (POST /friends), accepting one (PATCH /friends/:id) and removing a friend or request (DELETE /friends/:id).
class FriendshipsController < ApplicationController
  before_action :require_login

  # GET /friends
  def index
    @friends = current_account.friends.order(:first_name, :last_name)
    @received_requests = current_account.received_friendships.pending.includes(:requester).order(:created_at)
    @sent_requests = current_account.sent_friendships.pending.includes(:addressee).order(:created_at)
  end

  # POST /friends (the "Add friend" button on a public profile)
  def create
    addressee = Account.find_by(id: params[:addressee_id])
    return redirect_to(friendships_path, alert: "That person wasn't found") unless addressee

    friendship = current_account.sent_friendships.build(addressee: addressee)
    if friendship.save
      redirect_to public_profile_path(addressee), notice: "Friend request sent"
    else
      redirect_to public_profile_path(addressee), alert: friendship.errors.full_messages.to_sentence
    end
  end

  # PATCH /friends/:id. Only the person who received the request can accept it.
  def update
    friendship = current_account.received_friendships.pending.find_by(id: params[:id])
    return redirect_to(friendships_path, alert: "Friend request not found") unless friendship

    friendship.accept!
    redirect_to friendships_path, notice: "Friend request accepted"
  end

  # DELETE /friends/:id. Either side can remove a friend, decline a request, or cancel one they sent.
  # 303 See Other so the browser follows with a GET:
  def destroy
    friendship = Friendship.involving(current_account).find_by(id: params[:id])
    return redirect_to(friendships_path, alert: "Friend not found", status: :see_other) unless friendship

    friendship.destroy
    notice = friendship.accepted? ? "Friend removed" : "Friend request removed"
    back = params[:from] == "profile" ? public_profile_path(friendship.other_than(current_account)) : friendships_path
    redirect_to back, notice: notice, status: :see_other
  end
end
