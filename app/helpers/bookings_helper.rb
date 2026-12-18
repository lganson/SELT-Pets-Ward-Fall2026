# frozen_string_literal: true

module BookingsHelper
  def booking_is_past?(booking)
    booking.settled? || (booking.post.end_date.present? && booking.post.end_date < Date.current)
  end

  def booking_live_status_line(booking)
    post = booking.post
    today = Date.current

    if booking.settled?
      "Completed · Payment settled"
    elsif post.end_date.present? && post.end_date < today
      "Completed · Ready to settle"
    elsif post.start_date.present? && post.start_date > today
      days = (post.start_date - today).to_i
      days == 1 ? "Starts tomorrow" : "Starts in #{days} days"
    elsif post.start_date.present? && post.end_date.present? && (post.start_date..post.end_date).cover?(today)
      logged = booking.task_executions.where(performed_at: today.all_day).count
      expected = post.care_tasks.sum { |t| t.times_per_day.to_i }
      if expected.positive?
        "In progress · #{logged} of #{expected} #{'visit'.pluralize(expected)} logged today"
      else
        "In progress today"
      end
    else
      "Confirmed stay"
    end
  end
end
