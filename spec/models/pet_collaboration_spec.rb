# frozen_string_literal: true

require "rails_helper"

# Issue #49: an owner shares a pet with another account so they can help manage it.
RSpec.describe PetCollaboration, type: :model do
  let(:mowgli_mom) { create(:account, first_name: "mowgli_mom") }
  let(:sam_sits) { create(:account, first_name: "sam_sits") }
  let(:mowgli) { create(:pet, name: "Mowgli", pet_owner_profile: mowgli_mom.pet_owner_profile) }

  it "one share per pet per user" do
    create(:pet_collaboration, pet: mowgli, account: sam_sits)

    duplicate = build(:pet_collaboration, pet: mowgli, account: sam_sits)
    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:base]).to include("This pet is already shared with that person")

    # The unique index on [pet_id, account_id] makes the database refuse it too:
    # https://api.rubyonrails.org/classes/ActiveRecord/RecordNotUnique.html
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "cannot share with yourself" do
    share = build(:pet_collaboration, pet: mowgli, account: mowgli_mom)

    expect(share).not_to be_valid
    expect(share.errors[:base]).to include("You can't share a pet with yourself")
  end

  it "needs the collaborator to have a pet owner profile" do
    sitter_only = create(:account, role_pet_owner: "0", role_caretaker: "1")
    share = build(:pet_collaboration, pet: mowgli, account: sitter_only)

    expect(share).not_to be_valid
    expect(share.errors[:base]).to include("That person needs a pet owner profile to help manage pets")
  end

  it "only allows pending or accepted" do
    share = create(:pet_collaboration, pet: mowgli, account: sam_sits)

    expect(build(:pet_collaboration, pet: mowgli, account: sam_sits, status: "blocked")).not_to be_valid
    # update_column skips validations, so only the check constraint can stop it:
    # https://api.rubyonrails.org/classes/ActiveRecord/Persistence.html#method-i-update_column
    expect { share.update_column(:status, "blocked") }
      .to raise_error(ActiveRecord::StatementInvalid, /pet_collaborations_status_in_list/)
  end
end
