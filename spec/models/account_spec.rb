# frozen_string_literal: true

require 'rails_helper'

# Model specs for Account: verifying validations, security requirements,
# 1-to-1 profile associations, and the sign-up role requirement.
RSpec.describe "Account", type: :model do
  describe "validations" do
    # Business rule: Email is required
    it "requires an email" do
      account = build(:account, email: nil)
      expect(account).not_to be_valid
      expect(account.errors[:email]).to be_present
    end

    # Business rule: Email must be unique, ignoring casing differences
    it "requires email to be unique, case insensitive" do
      create(:account, email: "ava@example.com")
      duplicate_account = build(:account, email: "AVA@example.com")
      expect(duplicate_account).not_to be_valid
      expect(duplicate_account.errors[:email]).to include("has already been taken")
    end

    # Security rule: Password confirmation must match password
    it "requires password confirmation to match password" do
      account = build(:account, password: "SecurePassword123!", password_confirmation: "MismatchPass123!")
      expect(account).not_to be_valid
      expect(account.errors[:password_confirmation]).to include("doesn't match Password")
    end
  end

  describe "associations" do
    # Architectural rule: Composable 1-to-1 profile associations
    it "has zero or one pet owner profile" do
      association = Account.reflect_on_association(:pet_owner_profile)
      expect(association).not_to be_nil
      expect(association.macro).to eq(:has_one)
    end

    it "has zero or one caretaker profile" do
      association = Account.reflect_on_association(:caretaker_profile)
      expect(association).not_to be_nil
      expect(association.macro).to eq(:has_one)
    end
  end

  describe "sign up profile requirement" do
    # Customer need: User must select at least one role (Pet Owner or Caretaker) on sign up
    it "requires at least one profile (pet owner or caretaker) on sign up" do
      account = build(:account, pet_owner_profile: nil, caretaker_profile: nil, role_pet_owner: "0", role_caretaker: "0", roles: [])
      expect(account).not_to be_valid
      expect(account.errors[:base]).to include("Choose at least one: pet owner or pet caretaker")
    end

    it "is valid when pet owner profile is present" do
      account = build(:account, :with_pet_owner_profile)
      expect(account).to be_valid
    end

    it "is valid when caretaker profile is present" do
      account = build(:account, :with_caretaker_profile)
      expect(account).to be_valid
    end

    it "is valid when both profiles are present" do
      account = build(:account, :with_pet_owner_profile, :with_caretaker_profile)
      expect(account).to be_valid
    end
  end

  describe "privacy_level" do
    it "defaults to standard" do
      account = build(:account, privacy_level: nil)
      account.valid?
      expect(account.privacy_level).to eq("standard")
    end

    it "accepts valid privacy levels" do
      %w[standard strict public].each do |level|
        account = build(:account, privacy_level: level)
        expect(account).to be_valid
      end
    end

    it "rejects invalid privacy levels" do
      account = build(:account, privacy_level: "invalid_level")
      expect(account).not_to be_valid
      expect(account.errors[:privacy_level]).to be_present
    end
  end

  describe "account updates and current password verification" do
    let(:account) { create(:account, password: "CurrentPass123!", password_confirmation: "CurrentPass123!") }

    it "allows updating attributes when current password is correct" do
      account.current_password = "CurrentPass123!"
      account.first_name = "Updated"
      expect(account).to be_valid
      expect(account.save).to be true
      expect(account.reload.first_name).to eq("Updated")
    end

    it "requires current password on update" do
      account.first_name = "Updated"
      expect(account).not_to be_valid
      expect(account.errors[:current_password]).to include("can't be blank")
    end

    it "rejects incorrect current password on update" do
      account.current_password = "WrongPassword123!"
      account.first_name = "Updated"
      expect(account).not_to be_valid
      expect(account.errors[:current_password]).to include("is incorrect")
    end

    it "allows updating password when current password is correct and new password is valid" do
      account.current_password = "CurrentPass123!"
      account.password = "NewSecurePass456!"
      account.password_confirmation = "NewSecurePass456!"
      expect(account).to be_valid
      expect(account.save).to be true
      expect(account.reload.authenticate("NewSecurePass456!")).to be_truthy
    end

    it "rejects updating password when new password confirmation does not match" do
      account.current_password = "CurrentPass123!"
      account.password = "NewSecurePass456!"
      account.password_confirmation = "MismatchPass456!"
      expect(account).not_to be_valid
      expect(account.errors[:password_confirmation]).to include("doesn't match Password")
    end

    it "rejects updating password when new password does not meet complexity requirements" do
      account.current_password = "CurrentPass123!"
      account.password = "simple"
      account.password_confirmation = "simple"
      expect(account).not_to be_valid
      expect(account.errors[:password]).to be_present
    end
  end

  # Remember me (issue #14): only a BCrypt digest of the token is stored.
  describe "remember-me token" do
    let(:account) { create(:account) }

    it "creates a token and stores only its digest" do
      token = account.remember!

      expect(token).to be_present
      expect(account.reload.remember_token_digest).to be_present
      expect(account.remember_token_digest).not_to eq(token)
    end

    it "matches the token it created" do
      token = account.remember!

      expect(account.remembered?(token)).to be(true)
    end

    it "rejects a different token" do
      account.remember!

      expect(account.remembered?("not-the-token")).to be(false)
    end

    it "creates a new token each time, invalidating the old one" do
      old_token = account.remember!
      account.remember!

      expect(account.remembered?(old_token)).to be(false)
    end

    it "forgets the token" do
      token = account.remember!
      account.forget!

      expect(account.reload.remember_token_digest).to be_nil
      expect(account.remembered?(token)).to be(false)
    end
  end
  describe "personal detail privacy" do
    # Issue #16, new details default to private, and visible_to? hides
    # private fields from other users.
    it "address and phone default to private" do
      account = create(:account)

      expect(account.phone_privacy).to eq("private")
      expect(account.address_privacy).to eq("private")
      expect(account.email_privacy).to eq("private")
    end

    it "visible_to? hides private fields from other users" do
      owner = create(:account, phone_number: "555-0100", address: "123 Main St")
      viewer = create(:account)

      expect(owner.visible_to?(owner, :phone)).to be true
      expect(owner.visible_to?(owner, :address)).to be true

      expect(owner.visible_to?(viewer, :phone)).to be false
      expect(owner.visible_to?(viewer, :address)).to be false

      owner.update!(phone_privacy: "public", current_password: "SecurePassword123!")
      expect(owner.visible_to?(viewer, :phone)).to be true
      expect(owner.visible_to?(viewer, :address)).to be false
    end

    it "treats friends only as private for now" do
      owner = create(:account, phone_privacy: "friends_only")
      viewer = create(:account)

      expect(owner.visible_to?(viewer, :phone)).to be false
    end

    it "only accepts public, friends only or private for each detail" do
      account = build(:account, phone_privacy: "everyone", address_privacy: "", email_privacy: "friends_only")

      expect(account).not_to be_valid
      expect(account.errors[:phone_privacy]).to be_present
      expect(account.errors[:address_privacy]).to be_present
      expect(account.errors[:email_privacy]).to be_empty
    end

    # Issue #156: each detail follows its own setting, whatever the account's privacy level,
    # and Friends only now checks for an accepted friendship (Account#friends_with?).
    it "visible_to? hides private details from everyone else" do
      owner = create(:account, privacy_level: "public", email_privacy: "private")
      friend = create(:account)
      create(:friendship, :accepted, requester: owner, addressee: friend)

      expect(owner.visible_to?(owner, :email)).to be true
      expect(owner.visible_to?(friend, :email)).to be false
      expect(owner.visible_to?(create(:account), :email)).to be false
      expect(owner.visible_to?(nil, :email)).to be false
    end

    it "visible_to? shows friends-only details to friends only" do
      owner = create(:account, email_privacy: "friends_only")
      friend = create(:account)
      requested = create(:account)
      create(:friendship, :accepted, requester: friend, addressee: owner)
      create(:friendship, :pending, requester: owner, addressee: requested)

      expect(owner.visible_to?(friend, :email)).to be true
      expect(owner.visible_to?(requested, :email)).to be false
      expect(owner.visible_to?(create(:account), :email)).to be false
    end
  end

  describe "#mutual_friends_with" do
    let(:me) { create(:account) }
    let(:them) { create(:account) }

    it "returns accepted friends both accounts share, whoever sent each request" do
      shared = create(:account)
      only_mine = create(:account)
      pending_shared = create(:account)
      create(:friendship, :accepted, requester: me, addressee: shared)
      create(:friendship, :accepted, requester: shared, addressee: them)
      create(:friendship, :accepted, requester: me, addressee: only_mine)
      create(:friendship, :accepted, requester: me, addressee: pending_shared)
      create(:friendship, :pending, requester: pending_shared, addressee: them)

      expect(me.mutual_friends_with(them)).to contain_exactly(shared)
    end

    it "never lists either account, even when they are friends with each other" do
      create(:friendship, :accepted, requester: me, addressee: them)

      expect(me.mutual_friends_with(them)).to be_empty
    end

    it "is empty for nil or yourself" do
      expect(me.mutual_friends_with(nil)).to be_empty
      expect(me.mutual_friends_with(me)).to be_empty
    end
  end

  # Issue #196 / #197: optional profile photo stored via Active Storage.
  describe "profile photo (avatar)" do
    it "accepts JPG, PNG and WebP images under 5 MB" do
      %w[mowgli.jpg mowgli.png mowgli.webp].each do |filename|
        account = build(:account)
        account.avatar.attach(
          io: File.open(Rails.root.join("spec/fixtures/files", filename)),
          filename: filename
        )

        expect(account).to be_valid
      end
    end

    it "rejects unsupported file types" do
      account = build(:account)
      account.avatar.attach(
        io: File.open(Rails.root.join("spec/fixtures/files/notes.txt")),
        filename: "notes.txt",
        content_type: "text/plain"
      )

      expect(account).not_to be_valid
      expect(account.errors[:avatar]).to include("must be a JPG, PNG or WebP")
    end

    it "rejects profile photos over 5 MB" do
      account = build(:account)
      big = StringIO.new("\xFF\xD8\xFF\xE0".b + ("\0" * 6.megabytes))
      account.avatar.attach(io: big, filename: "huge.jpg", content_type: "image/jpeg")

      expect(account).not_to be_valid
      expect(account.errors[:avatar]).to include("must be under 5 MB")
    end
  end
end
