# frozen_string_literal: true

require "rails_helper"

RSpec.describe CareTask, type: :model do
  let(:account) { FactoryBot.create(:account) }
  let(:pet_owner_profile) { account.pet_owner_profile }
  let(:pet) { FactoryBot.create(:pet, pet_owner_profile: pet_owner_profile, name: "Mowgli") }
  let(:post) { FactoryBot.create(:post, pet_owner_profile: pet_owner_profile, pets: [ pet ]) }

  subject(:care_task) { FactoryBot.build(:care_task, pet: pet) }

  describe "associations" do
    it "belongs to a pet" do
      expect(care_task).to respond_to(:pet)
      expect(care_task.pet).to eq(pet)
    end

    it "requires a pet" do
      care_task.pet = nil
      expect(care_task).not_to be_valid
      expect(care_task.errors[:pet]).to be_present
    end

    it "can be associated with posts through post_care_tasks" do
      care_task.save!
      post.care_tasks << care_task
      expect(post.care_tasks).to include(care_task)
      expect(care_task.posts).to include(post)
    end

    it "is destroyed when the pet is destroyed" do
      care_task.save!
      expect { pet.destroy }.to change { CareTask.exists?(care_task.id) }.from(true).to(false)
    end
  end

  describe "validations" do
    it "requires a name" do
      care_task.name = nil
      expect(care_task).not_to be_valid
      expect(care_task.errors[:name]).to include("can't be blank")
    end

    it "enforces uniqueness of name per pet (case-insensitive)" do
      care_task.save!
      duplicate = FactoryBot.build(:care_task, pet: pet, name: "feed")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:name]).to include("has already been added for this pet")
    end

    it "strips leading and trailing whitespace from name before uniqueness and presence checks" do
      care_task.save!
      padded_duplicate = FactoryBot.build(:care_task, pet: pet, name: "  Feed  ")
      expect(padded_duplicate).not_to be_valid
      expect(padded_duplicate.errors[:name]).to include("has already been added for this pet")

      blank_task = FactoryBot.build(:care_task, pet: pet, name: "   ")
      expect(blank_task).not_to be_valid
      expect(blank_task.errors[:name]).to include("can't be blank")
    end

    it "enforces case-insensitive uniqueness at the database index level" do
      care_task.save!
      duplicate = FactoryBot.build(:care_task, pet: pet, name: care_task.name.upcase)
      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows the same task name for different pets" do
      care_task.save!
      other_pet = FactoryBot.create(:pet, pet_owner_profile: pet_owner_profile, name: "Baloo")
      other_task = FactoryBot.build(:care_task, pet: other_pet, name: "Feed")
      expect(other_task).to be_valid
    end

    it "times_per_day is at least 1" do
      care_task.times_per_day = nil
      expect(care_task).not_to be_valid
      expect(care_task.errors.full_messages_for(:times_per_day)).to eq([ "Times per day can't be blank" ])

      care_task.times_per_day = 0
      expect(care_task).not_to be_valid
      expect(care_task.errors[:times_per_day]).to include("must be at least 1")

      care_task.times_per_day = -1
      expect(care_task).not_to be_valid
      expect(care_task.errors[:times_per_day]).to include("must be at least 1")

      care_task.times_per_day = 1
      expect(care_task).to be_valid
    end

    it "duration is optional and positive when set" do
      care_task.duration = nil
      expect(care_task).to be_valid

      care_task.duration = 0
      expect(care_task).not_to be_valid
      expect(care_task.errors[:duration]).to include("must be greater than 0")

      care_task.duration = -5
      expect(care_task).not_to be_valid
      expect(care_task.errors[:duration]).to include("must be greater than 0")

      care_task.duration = 30
      expect(care_task).to be_valid
    end

    it "allows optional notes" do
      care_task.notes = "Special feeding instructions"
      expect(care_task).to be_valid
      expect(care_task.notes).to eq("Special feeding instructions")
    end

    describe "days_of_week" do
      it "defaults to an empty array (daily)" do
        expect(care_task.days_of_week).to eq([])
        expect(care_task.daily?).to be(true)
      end

      it "accepts valid days of the week" do
        care_task.times_per_day = 1
        care_task.days_of_week = %w[Mon Wed Fri]
        expect(care_task).to be_valid
        expect(care_task.days_of_week).to eq(%w[Mon Wed Fri])
        expect(care_task.daily?).to be(false)
        expect(care_task.times_per_week).to eq(3)
      end

      it "filters out blank values when setting days_of_week" do
        care_task.days_of_week = [ "", "Tue", "", "Thu" ]
        expect(care_task.days_of_week).to eq(%w[Tue Thu])
      end

      it "rejects invalid day names" do
        care_task.days_of_week = %w[Funday Mon]
        expect(care_task).not_to be_valid
        expect(care_task.errors[:days_of_week]).to include("contains invalid days: Funday")
      end

      it "treats 7 selected days as daily" do
        care_task.times_per_day = 1
        care_task.days_of_week = %w[Mon Tue Wed Thu Fri Sat Sun]
        expect(care_task.daily?).to be(true)
        expect(care_task.times_per_week).to eq(7)
      end

      it "deduplicates repeated days_of_week entries" do
        care_task.times_per_day = 1
        care_task.days_of_week = %w[Mon Mon]
        expect(care_task).to be_valid
        expect(care_task.days_of_week).to eq(%w[Mon])
        expect(care_task.daily?).to be(false)
        expect(care_task.times_per_week).to eq(1)
        expect(care_task.schedule_summary).to eq("x 1/week on Mon")
      end
    end

    describe "database check constraints" do
      it "enforces times_per_day >= 1 at the database level" do
        care_task.save!
        expect { care_task.update_column(:times_per_day, 0) }
          .to raise_error(ActiveRecord::StatementInvalid, /care_tasks_times_per_day_at_least_one/)
      end

      it "enforces duration IS NULL OR duration > 0 at the database level" do
        care_task.save!
        expect { care_task.update_column(:duration, nil) }.not_to raise_error
        expect { care_task.update_column(:duration, 0) }
          .to raise_error(ActiveRecord::StatementInvalid, /care_tasks_duration_positive/)
      end

      it "enforces non-blank name at the database level" do
        care_task.save!
        expect { care_task.update_column(:name, "   ") }
          .to raise_error(ActiveRecord::StatementInvalid, /care_tasks_name_not_blank/)
      end
    end
  end

  describe "helper methods" do
    it "#summary formats name and frequency without duration" do
      task = FactoryBot.build(:care_task, name: "Feed", times_per_day: 2, duration: nil)
      expect(task.summary).to eq("Feed x 2/day")
    end

    it "#summary formats name, frequency, and duration when present" do
      task = FactoryBot.build(:care_task, name: "Walk", times_per_day: 1, duration: 30)
      expect(task.summary).to eq("Walk x 1/day, 30 min")
    end

    it "#summary formats weekly schedule when days_of_week is specified" do
      task = FactoryBot.build(:care_task, name: "Litter Box", times_per_day: 1, duration: nil, days_of_week: %w[Mon Wed Fri])
      expect(task.summary).to eq("Litter Box x 3/week on Mon, Wed, Fri")
    end

    it "#summary formats weekly schedule with duration" do
      task = FactoryBot.build(:care_task, name: "Brush Coat", times_per_day: 1, duration: 15, days_of_week: %w[Tue Thu])
      expect(task.summary).to eq("Brush Coat x 2/week on Tue, Thu, 15 min")
    end

    it "#display_with_details includes summary, pet name, and notes" do
      task = FactoryBot.build(:care_task, pet: pet, name: "Medication", times_per_day: 1, duration: nil, notes: "Give with cheese")
      expect(task.display_with_details).to eq("Medication x 1/day (for Mowgli) - Give with cheese")
    end
  end
end
