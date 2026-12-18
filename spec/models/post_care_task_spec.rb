# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostCareTask, type: :model do
  let(:owner_profile) { create(:account).pet_owner_profile }
  let(:other_profile) { create(:account).pet_owner_profile }
  let(:mowgli) { create(:pet, pet_owner_profile: owner_profile, name: "Mowgli") }
  let(:baloo) { create(:pet, pet_owner_profile: owner_profile, name: "Baloo") }
  let(:foreign_pet) { create(:pet, pet_owner_profile: other_profile, name: "Shere Khan") }
  let(:post_record) { create(:post, pet_owner_profile: owner_profile, pets: [ mowgli ]) }

  describe "validations" do
    it "is valid when care_task belongs to a pet included in the post and owned by the post owner" do
      task = create(:care_task, pet: mowgli, name: "Morning Feed")
      join = described_class.new(post: post_record, care_task: task)

      expect(join).to be_valid
    end

    it "rejects attaching the same care_task twice to the same post" do
      task = create(:care_task, pet: mowgli, name: "Morning Feed")
      described_class.create!(post: post_record, care_task: task)
      duplicate = described_class.new(post: post_record, care_task: task)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:care_task_id]).to include("has already been added to this post")
    end

    it "rejects a care_task belonging to another owner's pet" do
      foreign_task = create(:care_task, pet: foreign_pet, name: "Roar")
      join = described_class.new(post: post_record, care_task: foreign_task)

      expect(join).not_to be_valid
      expect(join.errors[:care_task]).to include("must belong to the post owner")
    end

    it "rejects a care_task belonging to an owner's pet that is not selected in the post" do
      unselected_task = create(:care_task, pet: baloo, name: "Baloo Honey")
      join = described_class.new(post: post_record, care_task: unselected_task)

      expect(join).not_to be_valid
      expect(join.errors[:care_task]).to include("must belong to a pet included in this post")
    end
  end
end
