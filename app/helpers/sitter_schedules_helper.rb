# frozen_string_literal: true

module SitterSchedulesHelper
  THEME_COUNT = 6

  def booking_theme_class(post)
    return "booking-theme-0" unless post&.id

    "booking-theme-#{post.id.abs % THEME_COUNT}"
  end

  # Builds Sun-Sat week rows covering the scheduled days for a real spanning calendar grid.
  def sitter_calendar_weeks(schedule)
    return [] if schedule.empty?

    first_day = schedule.days.first.date
    last_day  = schedule.days.last.date

    # Show at least a 2-week window, or full month(s) when spanning further.
    grid_start = first_day.beginning_of_week(:sunday)
    min_end    = [ last_day, grid_start + 13.days ].max
    grid_end   = min_end.end_of_week(:sunday)

    (grid_start..grid_end).each_slice(7).to_a
  end

  # Returns spanning bar segments for a single 7-day week array.
  def sitter_week_bars(week_dates, posts)
    week_start = week_dates.first
    week_end   = week_dates.last

    posts.filter_map do |post|
      next if post.start_date.blank? || post.end_date.blank?
      next if post.end_date < week_start || post.start_date > week_end

      seg_start = [ post.start_date, week_start ].max
      seg_end   = [ post.end_date, week_end ].min
      start_col = (seg_start - week_start).to_i + 1
      span      = (seg_end - seg_start).to_i + 1

      {
        post: post,
        start_col: start_col,
        span: span,
        continues_left: post.start_date < week_start,
        continues_right: post.end_date > week_end
      }
    end
  end
end
