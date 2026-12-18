# frozen_string_literal: true

require "rails_helper"

RSpec.describe SitterSchedule do
  let(:sitter_account) { create(:account, role_pet_owner: "0", role_caretaker: "1") }
  let(:sitter_profile) { sitter_account.caretaker_profile }

  let(:owner) { create(:account, role_pet_owner: "1", role_caretaker: "0") }
  let(:pet1) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli") }
  let(:pet2) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Luna") }

  let(:base_date) { Date.current + 7 }

  def create_booked_post(title:, start_date:, end_date:, pet:, tasks: [])
    post = create(:post,
                  pet_owner_profile: owner.pet_owner_profile,
                  pets: [ pet ],
                  title: title,
                  start_date: start_date,
                  end_date: end_date,
                  visibility: "public",
                  care_tasks: tasks)
    offer = create(:offer, post: post, caretaker_profile: sitter_profile)
    Booking.accept!(offer)
    post.reload
  end

  describe "when sitter has no bookings" do
    it "is empty and returns an empty list of days" do
      schedule = described_class.new(sitter_profile)

      expect(schedule).to be_empty
      expect(schedule.days).to be_empty
      expect(schedule.booked_posts).to be_empty
    end
  end

  describe "with a single booking" do
    let!(:task) { create(:care_task, pet: pet1, name: "Walk", times_per_day: 2, duration: 30) }
    let!(:booked_post) do
      create_booked_post(title: "Weekend care",
                         start_date: base_date,
                         end_date: base_date + 1,
                         pet: pet1,
                         tasks: [ task ])
    end

    it "aggregates days across the booking date range" do
      schedule = described_class.new(sitter_profile)

      expect(schedule).not_to be_empty
      expect(schedule.days.size).to eq(2)
      expect(schedule.days.map(&:date)).to eq([
        base_date,
        base_date + 1
      ])

      day1 = schedule.days.first
      expect(day1.visits).to eq(2)
      expect(day1.duration_minutes).to eq(60)
      expect(day1.summary_text).to eq("2 visits, about 60 min")
      expect(day1.booking_entries.size).to eq(1)
      expect(day1.booking_entries.first.post.title).to eq("Weekend care")
    end
  end

  describe "with multiple overlapping bookings" do
    let!(:walk) { create(:care_task, pet: pet1, name: "Walk", times_per_day: 2, duration: 30) }
    let!(:feed) { create(:care_task, pet: pet2, name: "Feed", times_per_day: 1, duration: 15) }

    let!(:post1) do
      create_booked_post(title: "Weekend care",
                         start_date: base_date,
                         end_date: base_date + 1,
                         pet: pet1,
                         tasks: [ walk ])
    end

    let!(:post2) do
      create_booked_post(title: "Cat sitting",
                         start_date: base_date + 1,
                         end_date: base_date + 2,
                         pet: pet2,
                         tasks: [ feed ])
    end

    it "groups tasks and posts by day and combines overlapping workload" do
      schedule = described_class.new(sitter_profile)

      expect(schedule.days.size).to eq(3)

      # Day 1: base_date (only Weekend care)
      day1 = schedule.days[0]
      expect(day1.date).to eq(base_date)
      expect(day1.booking_entries.map { |e| e.post.title }).to eq([ "Weekend care" ])
      expect(day1.visits).to eq(2)
      expect(day1.duration_minutes).to eq(60)

      # Day 2: base_date + 1 (both Weekend care AND Cat sitting)
      day2 = schedule.days[1]
      expect(day2.date).to eq(base_date + 1)
      expect(day2.booking_entries.map { |e| e.post.title }).to contain_exactly("Weekend care", "Cat sitting")
      expect(day2.visits).to eq(3) # 2 walks + 1 feeding
      expect(day2.duration_minutes).to eq(75) # 60 min + 15 min
      expect(day2.summary_text).to eq("3 visits, about 75 min")

      # Day 3: base_date + 2 (only Cat sitting)
      day3 = schedule.days[2]
      expect(day3.date).to eq(base_date + 2)
      expect(day3.booking_entries.map { |e| e.post.title }).to eq([ "Cat sitting" ])
      expect(day3.visits).to eq(1)
      expect(day3.duration_minutes).to eq(15)
    end
  end

  describe "with a booking that has no care tasks" do
    let!(:post_without_tasks) do
      create_booked_post(title: "Simple sitting",
                         start_date: base_date,
                         end_date: base_date,
                         pet: pet1,
                         tasks: [])
    end

    it "defaults to one scheduled visit per active day" do
      schedule = described_class.new(sitter_profile)

      day = schedule.days.first
      expect(day.visits).to eq(1)
      expect(day.duration_minutes).to eq(0)
      expect(day.summary_text).to eq("1 visit")
      expect(day.booking_entries.first.tasks).to be_empty
    end
  end

  describe "when bookings have gaps between them" do
    let(:month_one) { (Date.current + 1.month).beginning_of_month }
    let(:month_two) { (month_one + 1.month).beginning_of_month }

    before do
      create_booked_post(title: "Early Month Booking",
                         start_date: month_one,
                         end_date: month_one + 1,
                         pet: pet1)
      create_booked_post(title: "Late Month Booking",
                         start_date: month_one + 9,
                         end_date: month_one + 10,
                         pet: pet1)
      create_booked_post(title: "Next Month Booking",
                         start_date: month_two + 4,
                         end_date: month_two + 4,
                         pet: pet1)
    end

    it "eliminates days with no bookings scheduled" do
      schedule = described_class.new(sitter_profile)

      expect(schedule.days.map(&:date)).to eq([
        month_one,
        month_one + 1,
        month_one + 9,
        month_one + 10,
        month_two + 4
      ])
    end

    it "filters days by month when month is specified" do
      schedule = described_class.new(sitter_profile, month: month_two.strftime("%Y-%m"))

      expect(schedule.days.map(&:date)).to eq([ month_two + 4 ])
    end

    it "exposes available_months across scheduled bookings" do
      schedule = described_class.new(sitter_profile)

      expect(schedule.available_months).to eq([
        month_one,
        month_two
      ])
    end
  end

  describe "dependency injection of posts" do
    it "allows pre-loaded posts to be injected without hitting database associations" do
      fake_post = instance_double(Post,
                                  title: "Mock post",
                                  start_date: base_date,
                                  end_date: base_date,
                                  care_tasks: [])
      schedule = described_class.new(sitter_profile, posts: [ fake_post ])

      expect(schedule.booked_posts).to eq([ fake_post ])
      expect(schedule.days.first.booking_entries.first.post.title).to eq("Mock post")
    end
  end
end
