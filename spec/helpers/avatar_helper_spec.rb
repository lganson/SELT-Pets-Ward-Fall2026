# frozen_string_literal: true

require "rails_helper"

# Helper specs: https://rspec.info/features/7-1/rspec-rails/helper-specs/helper-spec/
# `helper` is a view context that already includes the helper module under test.
RSpec.describe AvatarHelper, type: :helper do
  # Plain structs stand in for an Account so no database rows are needed:
  # https://docs.ruby-lang.org/en/3.4/Struct.html
  let(:account_class) { Struct.new(:first_name, :last_name) }

  describe "#account_initials" do
    it "returns a question mark when there is no account" do
      expect(helper.account_initials(nil)).to eq("?")
    end

    it "returns a question mark when both names are blank" do
      expect(helper.account_initials(account_class.new("", nil))).to eq("?")
    end

    it "returns the upcased first letters of the first and last name" do
      expect(helper.account_initials(account_class.new("ada", "lovelace"))).to eq("AL")
    end

    it "returns just the first initial when the last name is missing" do
      expect(helper.account_initials(account_class.new("Sam", nil))).to eq("S")
    end

    it "returns just the last initial when the first name is missing" do
      expect(helper.account_initials(account_class.new(nil, "Sitter"))).to eq("S")
    end
  end

  # Issue #196 / #197: guards against rendering unsaved/invalid Active Storage blobs.
  describe "#account_has_persisted_avatar?" do
    it "returns falsey when account is nil or has no attached avatar" do
      expect(helper.account_has_persisted_avatar?(nil)).to be_falsey
      expect(helper.account_has_persisted_avatar?(create(:account))).to be_falsey
    end

    it "returns falsey when the attached avatar blob has not been persisted" do
      account = create(:account)
      account.avatar.attach(
        io: File.open(Rails.root.join("spec/fixtures/files/notes.txt")),
        filename: "notes.txt",
        content_type: "text/plain"
      )

      expect(helper.account_has_persisted_avatar?(account)).to be_falsey
    end

    it "returns true when the account has a persisted avatar" do
      account = create(:account)
      account.skip_current_password_check = true
      account.avatar.attach(
        io: File.open(Rails.root.join("spec/fixtures/files/mowgli.jpg")),
        filename: "mowgli.jpg",
        content_type: "image/jpeg"
      )
      account.save!

      expect(helper.account_has_persisted_avatar?(account)).to be true
    end
  end
end
