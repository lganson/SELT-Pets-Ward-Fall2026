# frozen_string_literal: true

require "rails_helper"

# Issue #49: who can manage a shared pet. The owner can do everything; an accepted
# co-manager can view and edit but not delete or change who it's shared with.
# Pundit policies are plain Ruby objects, so they're tested by calling them directly:
# https://github.com/varvet/pundit#rspec
RSpec.describe PetPolicy do
  let(:mowgli_mom) { create(:account, first_name: "mowgli_mom") }
  let(:sam_sits) { create(:account, first_name: "sam_sits") }
  let(:lee_walks) { create(:account, first_name: "lee_walks") }
  let(:mowgli) { create(:pet, name: "Mowgli", pet_owner_profile: mowgli_mom.pet_owner_profile) }

  def policy(account)
    described_class.new(account, mowgli)
  end

  it "co-managers can edit but not delete" do
    create(:pet_collaboration, :accepted, pet: mowgli, account: sam_sits)

    expect(policy(sam_sits).show?).to be(true)
    expect(policy(sam_sits).update?).to be(true)
    expect(policy(sam_sits).destroy?).to be(false)
    expect(policy(sam_sits).share?).to be(false)
    expect(policy(mowgli_mom).destroy?).to be(true)

    # A share that hasn't been accepted yet, or no share at all, gives no access.
    create(:pet_collaboration, pet: mowgli, account: lee_walks)
    expect(policy(lee_walks).update?).to be(false)
    expect(policy(nil).show?).to be(false)
  end

  it "owner can revoke a share" do
    share = create(:pet_collaboration, :accepted, pet: mowgli, account: sam_sits)

    expect(policy(mowgli_mom).share?).to be(true)
    share.destroy

    # A fresh policy re-reads the shares, so the old co-manager loses access right away.
    expect(policy(sam_sits).show?).to be(false)
    expect(policy(sam_sits).update?).to be(false)
  end
end
