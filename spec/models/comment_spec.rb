# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comment, type: :model do
  let(:owner_profile) { create(:account).pet_owner_profile }
  let(:pet) { create(:pet, pet_owner_profile: owner_profile) }
  let(:post_record) { create(:post, pet_owner_profile: owner_profile, pets: [ pet ], visibility: "public") }
  let(:author) { create(:account) }
  let(:comment) { build(:comment, post: post_record, account: author, body: "Great post!") }

  describe "associations" do
    it "belongs to a post" do
      expect(comment.post).to eq(post_record)
    end

    it "belongs to an account" do
      expect(comment.account).to eq(author)
    end
  end

  describe "validations" do
    it "is valid with valid attributes" do
      expect(comment).to be_valid
    end

    it "requires a body" do
      comment.body = ""
      expect(comment).not_to be_valid
      expect(comment.errors[:body]).to include("can't be blank")
      expect(comment.errors.full_messages).to include("Comment can't be blank")
    end

    it "rejects bodies that exceed 1000 characters" do
      comment.body = "a" * 1001
      expect(comment).not_to be_valid
      expect(comment.errors[:body]).to include("is too long (maximum is 1000 characters)")
    end

    it "accepts bodies up to 1000 characters" do
      comment.body = "a" * 1000
      expect(comment).to be_valid
    end
  end

  describe "authorization helper methods" do
    let(:post_owner) { owner_profile.account }
    let(:unrelated_user) { create(:account) }

    describe "#editable_by?" do
      it "returns true for the comment author" do
        expect(comment.editable_by?(author)).to be true
      end

      it "returns false for the post owner" do
        expect(comment.editable_by?(post_owner)).to be false
      end

      it "returns false for another user" do
        expect(comment.editable_by?(unrelated_user)).to be false
      end

      it "returns false for nil" do
        expect(comment.editable_by?(nil)).to be false
      end
    end

    describe "#deletable_by?" do
      it "returns true for the comment author" do
        expect(comment.deletable_by?(author)).to be true
      end

      it "returns true for the post owner" do
        expect(comment.deletable_by?(post_owner)).to be true
      end

      it "returns false for another user" do
        expect(comment.deletable_by?(unrelated_user)).to be false
      end

      it "returns false for nil" do
        expect(comment.deletable_by?(nil)).to be false
      end
    end
  end

  describe "parent associations and destruction" do
    it "destroys associated comments when post is destroyed" do
      comment.save!
      expect { post_record.destroy }.to change(Comment, :count).by(-1)
    end

    it "destroys associated comments when account is destroyed" do
      comment.save!
      expect { author.destroy }.to change(Comment, :count).by(-1)
    end
  end
end
