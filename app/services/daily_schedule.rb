# frozen_string_literal: true

# DailySchedule calculates day-by-day task occurrences, visits, and time estimates
# across a care request's date range (Issue #28, closes #113).
class DailySchedule
  Day = Struct.new(:date, :tasks, :visits, :duration_minutes, keyword_init: true) do
    def summary_text
      return "0 visits" if visits.zero?

      parts = [ "#{visits} #{'visit'.pluralize(visits)}" ]
      parts << "about #{duration_minutes} min" if duration_minutes.positive?
      parts.join(", ")
    end

    def weekday_short
      date.strftime("%a")
    end

    def date_formatted
      date.strftime("%b %-d")
    end
  end

  attr_reader :post

  def initialize(post, tasks: nil)
    @post = post
    @tasks = tasks
  end

  def tasks
    @tasks || (post.present? ? post.care_tasks : [])
  end

  def days
    return [] unless valid_range?

    @days ||= (post.start_date..post.end_date).map do |date|
      build_day(date)
    end
  end

  def has_tasks?
    tasks.any?
  end

  def empty?
    !has_tasks? || days.empty?
  end

  private

  def valid_range?
    post.present? &&
      post.start_date.present? &&
      post.end_date.present? &&
      post.end_date >= post.start_date
  end

  def build_day(date)
    day_name = date.strftime("%a")
    active_tasks = tasks.select do |task|
      task_active_on_day?(task, day_name)
    end

    visits = active_tasks.sum { |t| t.times_per_day.to_i }
    duration_minutes = active_tasks.sum { |t| t.times_per_day.to_i * t.duration.to_i }

    Day.new(
      date: date,
      tasks: active_tasks,
      visits: visits,
      duration_minutes: duration_minutes
    )
  end

  def task_active_on_day?(task, day_name)
    task.daily? || task.days_of_week.include?(day_name)
  end
end
