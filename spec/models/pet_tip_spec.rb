# frozen_string_literal: true

require "rails_helper"

# Issue #45: a pet tip a user shares, often started from a chatbot answer.
# A string describe, so this file loads before the PetTip model exists (test first).
RSpec.describe "PetTip", type: :model do
  let(:account) { create(:account) }

  # Validates and returns the error messages, so each check reads as one line.
  def errors_for(record)
    record.validate
    record.errors.full_messages
  end

  def tip(**attributes)
    PetTip.new({ account: account, title: "Can cats eat chocolate?", body: "Keep chocolate out of reach" }.merge(attributes))
  end

  it "requires a title and body" do
    expect(tip).to be_valid

    [ nil, "", "   " ].each do |blank|
      expect(errors_for(tip(title: blank))).to include("Title can't be blank")
      expect(errors_for(tip(body: blank))).to include("Body can't be blank")
    end
  end

  it "belongs to the author's account" do
    saved = tip.tap(&:save!)

    expect(saved.account).to eq(account)
    expect(account.pet_tips).to eq([ saved ])
    expect(errors_for(tip(account: nil))).to include("Account must exist")
  end

  it "limits the title to 150 characters and the body to 2000" do
    expect(tip(title: "a" * 150, body: "b" * 2000)).to be_valid
    expect(errors_for(tip(title: "a" * 151))).to include("Title is too long (maximum is 150 characters)")
    expect(errors_for(tip(body: "b" * 2001))).to include("Body is too long (maximum is 2000 characters)")
  end

  # AGENTS.md rule 9: the model rules are backed by database checks.
  it "has database checks for blank and too-long titles and bodies" do
    saved = tip.tap(&:save!)

    {
      { title: " " } => /pet_tips_title_not_blank/,
      { body: " " } => /pet_tips_body_not_blank/,
      { title: "a" * 151 } => /pet_tips_title_max_length/,
      { body: "b" * 2001 } => /pet_tips_body_max_length/
    }.each do |columns, constraint|
      # A savepoint per check, so one failed statement doesn't abort the rest.
      expect { PetTip.transaction(requires_new: true) { saved.update_columns(columns) } }
        .to raise_error(ActiveRecord::StatementInvalid, constraint)
    end
  end

  it "is removed with its account" do
    tip.save!
    expect { account.destroy }.to change(PetTip, :count).by(-1)
  end

  it "lists newest first" do
    older = create(:pet_tip, created_at: 2.days.ago)
    newer = create(:pet_tip, created_at: 1.day.ago)

    expect(PetTip.newest_first).to eq([ newer, older ])
  end

  it "validates image_url format and length in both the model and database" do
    expect(tip(image_url: "https://cdn.pixabay.com/photo/cat.jpg")).to be_valid
    expect(tip(image_url: "/sample_pets/sample_cat.svg")).to be_valid
    expect(errors_for(tip(image_url: "javascript:alert(1)"))).to include("Image url must be a valid image URL")

    too_long = "https://example.com/#{"a" * 485}"
    expect(errors_for(tip(image_url: too_long))).to include("Image url is too long (maximum is 500 characters)")

    saved = tip.tap(&:save!)
    expect { PetTip.transaction(requires_new: true) { saved.update_columns(image_url: too_long) } }
      .to raise_error(ActiveRecord::StatementInvalid, /pet_tips_image_url_max_length|value too long/)
  end
end
