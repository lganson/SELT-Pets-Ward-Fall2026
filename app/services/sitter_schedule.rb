# frozen_string_literal: true

# SitterSchedule aggregates day-by-day task occurrences, visits, and time estimates
# across all accepted bookings for a pet sitter (Issue #115, closes #116).
class SitterSchedule
  BookingEntry = Struct.new(:post, :tasks, :visits, :duration_minutes, keyword_init: true)

  Day = Struct.new(:date, :booking_entries, :visits, :duration_minutes, keyword_init: true) do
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

    def posts
      booking_entries.map(&:post)
    end
  end

  attr_reader :caretaker_profile, :date_range, :month

  def initialize(caretaker_profile, date_range: nil, posts: nil, month: nil)
    @caretaker_profile = caretaker_profile
    @date_range = date_range
    @posts = posts
    @month = month.presence
  end

  def booked_posts
    @booked_posts ||= @posts || query_booked_posts
  end

  def all_booking_days
    return [] if booked_posts.empty?

    range = computed_date_range
    return [] unless range

    @all_booking_days ||= range.filter_map do |date|
      day = build_day(date)
      day if day.booking_entries.any?
    end
  end

  def days
    @days ||= begin
      list = all_booking_days
      if month.present?
        list.select { |d| d.date.strftime("%Y-%m") == month }
      else
        list
      end
    end
  end

  def available_months
    all_booking_days.map { |d| d.date.beginning_of_month }.uniq
  end

  def has_bookings?
    booked_posts.any?
  end

  def empty?
    !has_bookings? || days.empty?
  end

  private

  def query_booked_posts
    return [] unless caretaker_profile.present?

    caretaker_profile.booked_posts.includes(:pets, care_tasks: :pet).order(:start_date)
  end

  def computed_date_range
    return date_range if date_range.present?

    starts = booked_posts.map(&:start_date).compact
    ends = booked_posts.map(&:end_date).compact
    return nil if starts.empty? || ends.empty?

    min_start = starts.min
    max_end = ends.max
    return nil if min_start.nil? || max_end.nil? || max_end < min_start

    min_start..max_end
  end

  def build_day(date)
    day_name = date.strftime("%a")
    active_posts = booked_posts.select do |post|
      post.start_date.present? && post.end_date.present? && (post.start_date..post.end_date).cover?(date)
    end

    entries = active_posts.map do |post|
      build_booking_entry(post, day_name)
    end

    total_visits = entries.sum(&:visits)
    total_duration = entries.sum(&:duration_minutes)

    Day.new(
      date: date,
      booking_entries: entries,
      visits: total_visits,
      duration_minutes: total_duration
    )
  end

  def build_booking_entry(post, day_name)
    tasks = post.care_tasks.select do |task|
      task.respond_to?(:daily?) && (task.daily? || (task.days_of_week.presence && task.days_of_week.include?(day_name)))
    end

    if tasks.any?
      visits = tasks.sum { |t| t.times_per_day.to_i }
      duration = tasks.sum { |t| t.times_per_day.to_i * t.duration.to_i }
    else
      visits = 1
      duration = 0
    end

    BookingEntry.new(
      post: post,
      tasks: tasks,
      visits: visits,
      duration_minutes: duration
    )
  end
end
