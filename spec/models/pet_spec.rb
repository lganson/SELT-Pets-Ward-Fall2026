# frozen_string_literal: true

require "rails_helper"

# Model specs for Pet (issue #6): a pet needs a name and species
# and always belongs to its owner's PetOwnerProfile.
RSpec.describe Pet, type: :model do
  describe "validations" do
    it "requires a name and species" do
      pet = build(:pet, name: nil, species: nil)

      expect(pet).not_to be_valid
      expect(pet.errors[:name]).to include("can't be blank")
      expect(pet.errors[:species]).to include("can't be blank")
    end

    it "is valid with only a name and species" do
      pet = build(:pet, breed: nil, age: nil, care_notes: nil)

      expect(pet).to be_valid
    end

    it "rejects negative ages" do
      pet = build(:pet, age: -1)
      expect(pet).not_to be_valid
      expect(pet.errors[:age]).to be_present
    end
  end

  describe "associations" do
    it "belongs to an owner profile" do
      owner = create(:account)
      pet = create(:pet, pet_owner_profile: owner.pet_owner_profile)

      expect(pet.pet_owner_profile).to eq(owner.pet_owner_profile)
      expect(owner.pet_owner_profile.pets).to include(pet)
    end

    it "is invalid without an owner profile" do
      pet = build(:pet, pet_owner_profile: nil)

      expect(pet).not_to be_valid
    end

    it "has many care tasks" do
      owner = create(:account)
      pet = create(:pet, pet_owner_profile: owner.pet_owner_profile)
      task = pet.care_tasks.create!(name: "Walk", times_per_day: 1)

      expect(pet.care_tasks).to include(task)
    end

    it "accepts nested attributes for care tasks" do
      owner = create(:account)
      pet = build(:pet, pet_owner_profile: owner.pet_owner_profile,
                        care_tasks_attributes: [ { name: "Morning Feed", times_per_day: 2 } ])
      expect(pet.save).to be(true)
      expect(pet.care_tasks.count).to eq(1)
      expect(pet.care_tasks.first.name).to eq("Morning Feed")
    end

    it "is destroyed when the owner profile is destroyed" do
      owner = create(:account)
      pet = create(:pet, pet_owner_profile: owner.pet_owner_profile)

      expect { owner.pet_owner_profile.destroy }.to change(Pet, :count).by(-1)
    end
  end

  describe "photo attachment" do
    let(:owner) { create(:account) }
    let(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile) }

    it "accepts a valid JPEG photo and allows removing it" do
      pet.photo.attach(io: StringIO.new("\xFF\xD8\xFF\xE0fakejpeg"), filename: "milo.jpg", content_type: "image/jpeg")
      expect(pet).to be_valid
      expect(pet.save).to be(true)
      expect(pet.photo).to be_attached

      pet.update!(remove_photo: "1")
      expect(pet.reload.photo).not_to be_attached
    end

    it "rejects unsupported content types" do
      pet.photo.attach(io: StringIO.new("not an image"), filename: "notes.txt", content_type: "text/plain")

      expect(pet).not_to be_valid
      expect(pet.errors[:photo]).to include("must be a JPEG, PNG, or WebP image")
    end

    it "rejects photos larger than 5 MB" do
      pet.photo.attach(io: StringIO.new("a" * (5.megabytes + 1)), filename: "huge.jpg", content_type: "image/jpeg")

      expect(pet).not_to be_valid
      expect(pet.errors[:photo]).to include("must be smaller than 5 MB")
    end
  end
end
