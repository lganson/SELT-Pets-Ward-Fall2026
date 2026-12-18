# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailySchedule do
  let(:owner) { create(:account, role_pet_owner: "1", role_caretaker: "0") }
  let(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile, name: "Mowgli") }
  let(:start_date) { Date.current.next_occurring(:sunday) }
  let(:post) do
    create(:post,
           pet_owner_profile: owner.pet_owner_profile,
           pets: [ pet ],
           start_date: start_date,
           end_date: start_date + 2)
  end

  describe "#days" do
    it "builds one entry per day in the range" do
      schedule = described_class.new(post)

      expect(schedule.days.size).to eq(3)
      expect(schedule.days.map(&:date)).to eq([
        start_date,
        start_date + 1,
        start_date + 2
      ])
    end

    it "totals visits and minutes per day" do
      feed = create(:care_task, pet: pet, name: "Feed", times_per_day: 2, duration: nil)
      walk = create(:care_task, pet: pet, name: "Walk", times_per_day: 1, duration: 30)
      post.care_tasks << [ feed, walk ]

      schedule = described_class.new(post)

      schedule.days.each do |day|
        expect(day.visits).to eq(3)
        expect(day.duration_minutes).to eq(30)
        expect(day.summary_text).to eq("3 visits, about 30 min")
      end
    end

    it "counts tasks without a duration as visits only" do
      feed = create(:care_task, pet: pet, name: "Feed", times_per_day: 2, duration: nil)
      post.care_tasks << feed

      schedule = described_class.new(post)

      schedule.days.each do |day|
        expect(day.visits).to eq(2)
        expect(day.duration_minutes).to eq(0)
        expect(day.summary_text).to eq("2 visits")
      end
    end

    it "only counts tasks matching specific days of the week" do
      # start_date is Sunday, start_date + 1 is Monday, start_date + 2 is Tuesday
      daily_feed = create(:care_task, pet: pet, name: "Feed", times_per_day: 1, duration: nil, days_of_week: [])
      monday_meds = create(:care_task, pet: pet, name: "Meds", times_per_day: 1, duration: 15, days_of_week: [ "Mon" ])
      post.care_tasks << [ daily_feed, monday_meds ]

      schedule = described_class.new(post)
      days = schedule.days

      # Sunday
      expect(days[0].date.strftime("%a")).to eq("Sun")
      expect(days[0].visits).to eq(1)
      expect(days[0].duration_minutes).to eq(0)
      expect(days[0].summary_text).to eq("1 visit")

      # Monday
      expect(days[1].date.strftime("%a")).to eq("Mon")
      expect(days[1].visits).to eq(2)
      expect(days[1].duration_minutes).to eq(15)
      expect(days[1].summary_text).to eq("2 visits, about 15 min")

      # Tuesday
      expect(days[2].date.strftime("%a")).to eq("Tue")
      expect(days[2].visits).to eq(1)
      expect(days[2].duration_minutes).to eq(0)
      expect(days[2].summary_text).to eq("1 visit")
    end

    it "uses injected pre-loaded tasks without querying post.care_tasks" do
      feed = create(:care_task, pet: pet, name: "Feed", times_per_day: 1)
      schedule = described_class.new(post, tasks: [ feed ])

      expect(schedule.has_tasks?).to be(true)
      expect(schedule.days.first.tasks).to eq([ feed ])
    end

    it "returns an empty collection when date range is missing" do
      post.start_date = nil
      schedule = described_class.new(post)

      expect(schedule.days).to be_empty
      expect(schedule).to be_empty
    end
  end

  describe "#has_tasks? and #empty?" do
    it "recognizes when a post has no tasks" do
      schedule = described_class.new(post)

      expect(schedule.has_tasks?).to be(false)
      expect(schedule.empty?).to be(true)
    end

    it "recognizes when a post has tasks" do
      feed = create(:care_task, pet: pet, name: "Feed", times_per_day: 1)
      post.care_tasks << feed

      schedule = described_class.new(post)

      expect(schedule.has_tasks?).to be(true)
      expect(schedule.empty?).to be(false)
    end
  end
end
