# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Comments", type: :request do
  let(:post_owner) { create(:account) }
  let(:owner_profile) { post_owner.pet_owner_profile }
  let(:pet) { create(:pet, pet_owner_profile: owner_profile) }
  let(:published_post) { create(:post, pet_owner_profile: owner_profile, pets: [ pet ], visibility: "public", title: "Weekend care") }
  let(:private_post) { create(:post, pet_owner_profile: owner_profile, pets: [ pet ], visibility: "private", title: "Private care") }

  let(:author) { create(:account, first_name: "sam_sits") }
  let(:other_user) { create(:account, first_name: "other_user") }

  describe "POST /posts/:post_id/comments" do
    context "when unauthenticated" do
      it "redirects to the login page" do
        post post_comments_path(published_post), params: { comment: { body: "Is the cat OK with dogs?" } }
        expect(response).to redirect_to(login_path)
      end
    end

    context "when logged in" do
      before do
        post login_path, params: { email: author.email, password: "SecurePassword123!" }
      end

      it "creates a comment on a published post" do
        expect do
          post post_comments_path(published_post), params: { comment: { body: "Is the cat OK with dogs?" } }
        end.to change(Comment, :count).by(1)

        expect(response).to redirect_to(post_path(published_post))
        follow_redirect!
        expect(response.body).to include("Is the cat OK with dogs?")
        expect(response.body).to include("sam_sits")

        created_comment = Comment.last
        expect(created_comment.account).to eq(author)
        expect(created_comment.post).to eq(published_post)
      end

      # Issue #158: the comment's time shows in Central, not UTC.
      it "shows the comment time in Central time" do
        travel_to(central_time("2026-12-15 18:30")) do
          post post_comments_path(published_post), params: { comment: { body: "Is the cat OK with dogs?" } }
        end

        get post_path(published_post)
        expect(response.body).to include("Dec 15, 2026 6:30 pm")
      end

      it "rejects empty comments with an error message" do
        expect do
          post post_comments_path(published_post), params: { comment: { body: "" } }
        end.not_to change(Comment, :count)

        expect(response).to redirect_to(post_path(published_post))
        follow_redirect!
        expect(flash[:alert]).to eq("Comment can't be blank")
      end

      it "returns 404 when attempting to comment on someone else's private post" do
        post post_comments_path(private_post), params: { comment: { body: "Can I comment?" } }
        expect(response).to have_http_status(:not_found)
      end

      it "allows a friend to comment when comments are friends only" do
        create(:friendship, :accepted, requester: post_owner, addressee: author)
        published_post.update!(comment_permission: "friends_only")

        expect do
          post post_comments_path(published_post), params: { comment: { body: "Friend note" } }
        end.to change(Comment, :count).by(1)

        expect(response).to redirect_to(post_path(published_post))
      end

      it "rejects a non-friend when comments are friends only" do
        published_post.update!(comment_permission: "friends_only")

        expect do
          post post_comments_path(published_post), params: { comment: { body: "Stranger note" } }
        end.not_to change(Comment, :count)

        expect(response).to have_http_status(:forbidden)
        expect(response.body).to include("Only the owner's friends can comment")
      end

      it "rejects comments when comments are turned off" do
        create(:friendship, :accepted, requester: post_owner, addressee: author)
        published_post.update!(comment_permission: "off")

        expect do
          post post_comments_path(published_post), params: { comment: { body: "Anyone there?" } }
        end.not_to change(Comment, :count)

        expect(response).to have_http_status(:forbidden)
        expect(response.body).to include("Comments are turned off for this post")
      end
    end
  end

  describe "authorization and modification" do
    let!(:comment) { create(:comment, post: published_post, account: author, body: "Original comment") }

    describe "GET /posts/:post_id/comments/:id/edit" do
      it "allows the author to access edit" do
        post login_path, params: { email: author.email, password: "SecurePassword123!" }
        get edit_post_comment_path(published_post, comment)
        expect(response).to have_http_status(:ok)
      end

      it "prevents other users from editing" do
        post login_path, params: { email: other_user.email, password: "SecurePassword123!" }
        get edit_post_comment_path(published_post, comment)
        expect(response).to have_http_status(:forbidden)
      end

      it "prevents the post owner from editing someone else's comment" do
        post login_path, params: { email: post_owner.email, password: "SecurePassword123!" }
        get edit_post_comment_path(published_post, comment)
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe "PATCH /posts/:post_id/comments/:id" do
      it "author can edit their comment" do
        post login_path, params: { email: author.email, password: "SecurePassword123!" }
        patch post_comment_path(published_post, comment), params: { comment: { body: "Updated comment text" } }
        expect(response).to redirect_to(post_path(published_post))
        expect(comment.reload.body).to eq("Updated comment text")
      end

      it "returns 422 unprocessable content when updating with an empty body" do
        post login_path, params: { email: author.email, password: "SecurePassword123!" }
        patch post_comment_path(published_post, comment), params: { comment: { body: "" } }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Comment can&#39;t be blank")
        expect(comment.reload.body).to eq("Original comment")
      end

      it "returns 422 unprocessable content when updating with an overlong body" do
        post login_path, params: { email: author.email, password: "SecurePassword123!" }
        patch post_comment_path(published_post, comment), params: { comment: { body: "a" * 1001 } }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("is too long")
        expect(comment.reload.body).to eq("Original comment")
      end

      it "other users cannot edit someone else's comment" do
        post login_path, params: { email: other_user.email, password: "SecurePassword123!" }
        patch post_comment_path(published_post, comment), params: { comment: { body: "Hacked comment" } }
        expect(response).to have_http_status(:forbidden)
        expect(comment.reload.body).to eq("Original comment")
      end

      it "post owner cannot edit someone else's comment" do
        post login_path, params: { email: post_owner.email, password: "SecurePassword123!" }
        patch post_comment_path(published_post, comment), params: { comment: { body: "Owner edited comment" } }
        expect(response).to have_http_status(:forbidden)
        expect(comment.reload.body).to eq("Original comment")
      end
    end

    describe "DELETE /posts/:post_id/comments/:id" do
      it "author can delete their comment" do
        post login_path, params: { email: author.email, password: "SecurePassword123!" }
        expect do
          delete post_comment_path(published_post, comment)
        end.to change(Comment, :count).by(-1)
        expect(response).to redirect_to(post_path(published_post))
      end

      it "post owner can delete any comment" do
        post login_path, params: { email: post_owner.email, password: "SecurePassword123!" }
        expect do
          delete post_comment_path(published_post, comment)
        end.to change(Comment, :count).by(-1)
        expect(response).to redirect_to(post_path(published_post))
      end

      it "other users cannot delete someone else's comment" do
        post login_path, params: { email: other_user.email, password: "SecurePassword123!" }
        expect do
          delete post_comment_path(published_post, comment)
        end.not_to change(Comment, :count)
        expect(response).to have_http_status(:forbidden)
      end

      it "redirects back to the post when the comment is not found" do
        post login_path, params: { email: author.email, password: "SecurePassword123!" }
        delete post_comment_path(published_post, id: 0)
        expect(response).to redirect_to(post_path(published_post))
        expect(flash[:alert]).to eq("Comment not found")
      end
    end
  end

  # Issue #36: the owner picks who can comment from Edit Post.
  describe "PATCH /posts/:id comment_permission" do
    it "lets the owner turn comments off" do
      post login_path, params: { email: post_owner.email, password: "SecurePassword123!" }

      patch post_path(published_post), params: { post: { comment_permission: "off" } }

      expect(response).to redirect_to(posts_path)
      expect(published_post.reload.comment_permission).to eq("off")
    end
  end
end
