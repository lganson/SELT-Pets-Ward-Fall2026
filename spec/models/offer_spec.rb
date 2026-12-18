# frozen_string_literal: true

require "rails_helper"

# Issue #30: a sitter's offer to take a published post.
RSpec.describe Offer, type: :model do
  let(:owner_profile) { create(:account).pet_owner_profile }
  let(:published_post) do
    create(:post, visibility: "public", pet_owner_profile: owner_profile,
                  pets: [ create(:pet, pet_owner_profile: owner_profile) ])
  end
  let(:sitter_profile) { create(:caretaker_profile) }

  it "is valid from a sitter on someone else's published post" do
    expect(build(:offer, post: published_post, caretaker_profile: sitter_profile)).to be_valid
  end

  it "requires a sitter profile" do
    offer = build(:offer, post: published_post, caretaker_profile: nil)
    expect(offer).not_to be_valid
    expect(offer.errors.full_messages).to include("Sitter profile must exist")
  end

  it "one offer per sitter per post" do
    create(:offer, post: published_post, caretaker_profile: sitter_profile)
    second = build(:offer, post: published_post, caretaker_profile: sitter_profile)

    expect(second).not_to be_valid
    expect(second.errors.full_messages).to include("You already made an offer on this post")
    expect { second.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "cannot offer on your own post" do
    own_sitter_profile = create(:caretaker_profile, account: owner_profile.account)
    offer = build(:offer, post: published_post, caretaker_profile: own_sitter_profile)

    expect(offer).not_to be_valid
    expect(offer.errors.full_messages).to include("You can't make an offer on your own post")
  end

  it "only goes on a published post" do
    published_post.update!(visibility: "private")
    offer = build(:offer, post: published_post, caretaker_profile: sitter_profile)

    expect(offer).not_to be_valid
    expect(offer.errors.full_messages).to include("Offers can only be made on published posts")
  end

  it "can be withdrawn while pending" do
    offer = create(:offer, post: published_post, caretaker_profile: sitter_profile)
    expect(offer).to be_withdrawable

    offer.update_column(:status, "accepted")
    expect(offer).not_to be_withdrawable
  end

  # Issue #155: an offer whose post was deleted.
  describe "withdrawn by the owner" do
    let(:offer) { create(:offer, post: published_post, caretaker_profile: sitter_profile) }

    it "keeps the post's title once the post is gone" do
      offer.update!(status: "withdrawn", post: nil, post_title: "Weekend care")

      expect(offer.reload.post).to be_nil
      expect(offer.status_name).to eq("Withdrawn")
      expect(offer.withdrawn_text).to eq("Withdrawn: the owner deleted Weekend care")
      expect(offer).not_to be_withdrawable
    end

    it "only a withdrawn offer can be without a post" do
      offer.post = nil
      expect(offer).not_to be_valid
      expect(offer.errors.full_messages).to include("Post must exist")
    end

    it "has a database check that a withdrawn offer keeps a title" do
      expect { offer.update_columns(status: "withdrawn", post_id: nil, post_title: nil) }
        .to raise_error(ActiveRecord::StatementInvalid, /offers_withdrawn_has_title/)
    end
  end

  it "status is pending, accepted, declined or withdrawn, and starts pending" do
    expect(Offer.new.status).to eq("pending")
    expect(build(:offer, post: published_post, caretaker_profile: sitter_profile, status: "maybe")).not_to be_valid

    offer = create(:offer, post: published_post, caretaker_profile: sitter_profile)
    expect { offer.update_column(:status, "maybe") }
      .to raise_error(ActiveRecord::StatementInvalid, /offers_status_in_list/)
  end

  it "keeps the message to 1,000 characters" do
    expect(build(:offer, post: published_post, caretaker_profile: sitter_profile, message: "a" * 1000)).to be_valid

    long = build(:offer, post: published_post, caretaker_profile: sitter_profile, message: "a" * 1001)
    expect(long).not_to be_valid
    expect(long.errors.full_messages).to include("Message is too long (maximum is 1000 characters)")
  end

  # Issue #155: a pending offer is kept as withdrawn instead (post_spec.rb), so this uses an answered one.
  it "is removed with its post once answered" do
    create(:offer, post: published_post, caretaker_profile: sitter_profile, status: "declined")
    expect { published_post.destroy }.to change(Offer, :count).by(-1)
  end

  it "is removed with its sitter profile" do
    create(:offer, post: published_post, caretaker_profile: sitter_profile)
    expect { sitter_profile.destroy }.to change(Offer, :count).by(-1)
  end

  # Issue #38: the sitter's price for the stay.
  describe "amount" do
    it "amount defaults to the post's quoted price" do
      published_post.update!(quoted_price: "120", price_unit: "total")
      expect(described_class.new(post: published_post).amount_cents).to eq(12_000)

      # A per-day price defaults to the whole stay: $40 a day for 3 days.
      published_post.update!(quoted_price: "40", price_unit: "per_day")
      expect(described_class.new(post: published_post).amount_cents).to eq(12_000)
      expect(described_class.new(post: published_post).amount).to eq("120")
    end

    it "keeps a price the sitter typed over the quoted one" do
      published_post.update!(quoted_price: "120", price_unit: "total")
      offer = build(:offer, post: published_post, caretaker_profile: sitter_profile, amount: "100")

      expect(offer.amount_cents).to eq(10_000)
    end

    it "amount must be positive" do
      %w[0 -5].each do |amount|
        offer = build(:offer, post: published_post, caretaker_profile: sitter_profile, amount: amount)
        expect(offer).not_to be_valid
        expect(offer.errors.full_messages).to include("Your price must be greater than 0")
      end

      offer = create(:offer, post: published_post, caretaker_profile: sitter_profile, amount: "100")
      expect { offer.update_column(:amount_cents, 0) }
        .to raise_error(ActiveRecord::StatementInvalid, /offers_amount_positive/)
    end

    it "needs an amount when the post has no quoted price" do
      offer = build(:offer, post: published_post, caretaker_profile: sitter_profile, amount: "")

      expect(offer).not_to be_valid
      expect(offer.errors.full_messages).to include("Your price can't be blank")
    end

    it "reads a price with cents" do
      offer = build(:offer, post: published_post, caretaker_profile: sitter_profile, amount: "40.50")

      expect(offer.amount_cents).to eq(4050)
      expect(offer.amount).to eq("40.50")

      offer.save!
      expect(described_class.find(offer.id).amount).to eq("40.50")
      expect(offer.amount_text).to eq("$40.50")
    end

    it "rejects a price that isn't a number" do
      offer = build(:offer, post: published_post, caretaker_profile: sitter_profile, amount: "lots")

      expect(offer).not_to be_valid
      expect(offer.errors.full_messages).to include("Your price is not a number")
    end

    # Review on !44: BigDecimal accepts these, but they can't be rounded to cents.
    it "rejects NaN and Infinity as not a number instead of raising" do
      [ "NaN", "Infinity", "-Infinity" ].each do |value|
        offer = build(:offer, post: published_post, caretaker_profile: sitter_profile, amount: value)

        expect(offer).not_to be_valid
        expect(offer.errors.full_messages).to include("Your price is not a number")
      end
    end

    it "an offer sent before prices has no amount and can still be declined" do
      offer = create(:offer, post: published_post, caretaker_profile: sitter_profile)
      offer.update_column(:amount_cents, nil)
      offer = described_class.find(offer.id)

      expect(offer.amount_text).to be_nil
      expect(offer.update(status: "declined")).to be(true)
    end
  end
end
