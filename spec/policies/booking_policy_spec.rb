# frozen_string_literal: true

require "rails_helper"

# Issue #41: only the owner and the booked sitter can read a booking's care timeline.
RSpec.describe BookingPolicy do
  let(:owner) { create(:account, first_name: "Mowgli") }
  let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
  let(:stranger) { create(:account, first_name: "Lee", role_pet_owner: "0", role_caretaker: "1") }
  let(:booking) do
    profile = owner.pet_owner_profile
    post = create(:post, visibility: "public", pet_owner_profile: profile, pets: [ create(:pet, pet_owner_profile: profile) ])
    create(:booking, offer: create(:offer, post: post, caretaker_profile: sitter.caretaker_profile))
  end

  def timeline?(account)
    described_class.new(account, booking).timeline?
  end

  it "lets the owner and the booked sitter read the timeline" do
    expect(timeline?(owner)).to be(true)
    expect(timeline?(sitter)).to be(true)
  end

  it "refuses everyone else, even for a public post" do
    expect(timeline?(stranger)).to be(false)
    expect(timeline?(nil)).to be(false)
  end
end
