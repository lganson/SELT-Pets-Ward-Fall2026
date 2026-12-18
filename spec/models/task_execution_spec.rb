# frozen_string_literal: true

require "rails_helper"

# Issue #40: the booked sitter records each care task as they do it.
# A string describe, so this file loads before the TaskExecution model exists (test first).
# travel_to controls the clock: https://api.rubyonrails.org/v7.2/classes/ActiveSupport/Testing/TimeHelpers.html
RSpec.describe "TaskExecution", type: :model do
  let(:booking) { create(:booking) }
  let(:post) { booking.post }
  let(:sitter_profile) { booking.offer.caretaker_profile }
  let(:feed) { create(:care_task, name: "Feed", times_per_day: 2, pet: post.pets.first) }

  before { post.care_tasks << feed }

  def first_day_at(time)
    Time.zone.parse("#{post.start_date} #{time}")
  end

  def log_feed(by: sitter_profile, note: nil, care_task: feed)
    TaskExecution.new(booking: booking, care_task: care_task, caretaker_profile: by, note: note)
  end

  def base_errors(execution)
    execution.valid?
    execution.errors[:base]
  end

  it "records the time it was logged" do
    travel_to first_day_at("08:00") do
      execution = log_feed(note: "Ate everything")

      expect(execution.save).to be(true)
      expect(execution.reload.performed_at).to eq(first_day_at("08:00"))
      expect(execution.note).to eq("Ate everything")
      expect(booking.task_executions).to eq([ execution ])
      expect(execution.progress_text).to eq("Feed 1 of 2 done today")
    end
  end

  it "cannot exceed times per day" do
    travel_to first_day_at("18:00") do
      2.times { log_feed.save! }
      third = log_feed

      expect(third).not_to be_valid
      expect(third.errors[:base]).to include("Feed is already done 2 of 2 times today")
    end

    # A new day starts the count again.
    travel_to first_day_at("08:00") + 1.day do
      expect(log_feed).to be_valid
    end
  end

  # Issue #158: a task done at 6:30pm Central belongs to that Central day, not the next UTC one.
  it "on_day groups by the Central date" do
    travel_to(central_time("#{post.start_date} 18:30")) { log_feed.save! }

    expect(TaskExecution.on_day(post.start_date).count).to eq(1)
    expect(TaskExecution.on_day(post.start_date + 1).count).to eq(0)
  end

  it "only within the booking dates" do
    travel_to first_day_at("23:59") - 1.day do
      expect(base_errors(log_feed)).to include("This booking isn't active today")
    end

    travel_to Time.zone.parse("#{post.end_date} 08:00") do
      expect(log_feed).to be_valid
    end

    travel_to Time.zone.parse("#{post.end_date} 08:00") + 1.day do
      expect(base_errors(log_feed)).to include("This booking isn't active today")
    end
  end

  it "only the booked sitter can log" do
    travel_to first_day_at("08:00") do
      stranger = create(:caretaker_profile)
      expect(base_errors(log_feed(by: stranger))).to include("Only the booked sitter can record tasks")

      walk = create(:care_task, name: "Walk", pet: create(:pet))
      expect(base_errors(log_feed(care_task: walk))).to include("That task isn't part of this booking")
    end
  end

  it "keeps the note to 1000 characters, in the model and the database" do
    travel_to first_day_at("08:00") do
      expect(log_feed(note: "a" * 1000)).to be_valid

      too_long = log_feed(note: "a" * 1001)
      expect(too_long).not_to be_valid
      expect(too_long.errors[:note]).to include("is too long (maximum is 1000 characters)")

      execution = log_feed.tap(&:save!)
      expect { execution.update_column(:note, "a" * 1001) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  it "is removed with its booking, its care task or the sitter's profile" do
    [ :booking, :care_task, :caretaker_profile ].each do |parent|
      execution = create(:task_execution)

      expect { execution.public_send(parent).destroy }.to change(TaskExecution, :count).by(-1)
    end
  end

  # Issue #41: the care timeline lists records newest first, one line each.
  describe "for the care timeline" do
    it "words a record as the time, the task and the sitter" do
      execution = create(:task_execution, booking: booking, care_task: feed, performed_at: first_day_at("08:00"))

      # The date moves with the clock, so only its shape is checked, e.g. "Dec 20, 8:00 AM: Feed by Sam".
      expect(execution.timeline_text).to match(/\A[A-Z][a-z]{2} \d{1,2}, 8:00 AM: Feed by #{sitter_profile.account.first_name}\z/)
    end

    it "orders newest first, with the later id first on a tie" do
      morning = create(:task_execution, booking: booking, care_task: feed, performed_at: first_day_at("08:00"))
      next_day = first_day_at("18:00") + 1.day
      evening = create(:task_execution, booking: booking, care_task: feed, performed_at: next_day)
      also_evening = create(:task_execution, booking: booking, care_task: feed, performed_at: next_day)

      expect(booking.task_executions.newest_first).to eq([ also_evening, evening, morning ])
    end
  end
end
