# frozen_string_literal: true

# Issue #40: the booked sitter records a care task each time they do it, with the time and an optional note.
class TaskExecution < ApplicationRecord
  belongs_to :booking
  belongs_to :care_task
  belongs_to :caretaker_profile # who recorded it, always the booking's sitter

  # The record keeps the moment it was logged.
  before_validation { self.performed_at ||= Time.current }
  before_validation { self.note = note.presence }

  # Also checked in the database.
  validates :note, length: { maximum: 1000 }
  validate :care_task_is_on_the_booked_post
  validate :recorded_by_the_booked_sitter
  validate :booking_is_active
  validate :not_done_too_often, on: :create

  # Records performed on one calendar day, e.g. TaskExecution.on_day(Date.current).
  scope :on_day, ->(date) { where(performed_at: date.all_day) }

  # Newest first, for the care timeline. The id breaks a tie between two records made in the same second.
  scope :newest_first, -> { order(performed_at: :desc, id: :desc) }

  # e.g. "Feed 1 of 2 done today"
  def progress_text
    "#{care_task.name} #{same_day_count} of #{care_task.times_per_day} done today"
  end

  # Issue #41, e.g. "Dec 20, 8:00 AM: Feed by sam_sits".
  # strftime codes (%b month name, %-d day, %-l hour, %M minutes, %p AM/PM):
  # https://docs.ruby-lang.org/en/3.4/strftime_formatting_rdoc.html
  def timeline_text
    "#{performed_at.strftime('%b %-d, %-l:%M %p')}: #{care_task.name} by #{caretaker_profile.account.first_name}"
  end

  private

  # Records of this task on this booking, on the same day as this one.
  def same_day_count
    booking.task_executions.where(care_task: care_task).on_day(performed_at.to_date).count
  end

  def care_task_is_on_the_booked_post
    return if booking.nil? || care_task.nil? || booking.post.care_tasks.exists?(id: care_task_id)

    errors.add(:base, "That task isn't part of this booking")
  end

  def recorded_by_the_booked_sitter
    return if booking.nil? || caretaker_profile_id == booking.offer.caretaker_profile_id

    errors.add(:base, "Only the booked sitter can record tasks")
  end

  # The stay runs from the post's start date to its end date, both included.
  def booking_is_active
    return if booking.nil?

    post = booking.post
    return if post.start_date && post.end_date && (post.start_date..post.end_date).cover?(performed_at.to_date)

    errors.add(:base, "This booking isn't active today")
  end

  def not_done_too_often
    return if booking.nil? || care_task.nil?

    done = same_day_count
    times = care_task.times_per_day
    return if done < times

    errors.add(:base, "#{care_task.name} is already done #{done} of #{times} #{'time'.pluralize(times)} today")
  end
end
