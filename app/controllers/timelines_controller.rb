# frozen_string_literal: true

# Issue #41: what the booked sitter recorded and when, newest first (GET /posts/:post_id/timeline).
# Only the post's owner and the booked sitter can read it. Everyone else gets "Post not found"
class TimelinesController < ApplicationController
  include PostViewable

  before_action :require_login
  before_action :set_viewable_post
  before_action :set_booking

  def show
    # includes loads each record's task and sitter up front, so the page doesn't query once per record (no N+1):
    # https://guides.rubyonrails.org/v7.2/active_record_querying.html#eager-loading-associations
    executions = @booking.task_executions.includes(:care_task, caretaker_profile: :account).newest_first
    # A Hash of day => that day's records. group_by keeps the newest-first order.
    # https://docs.ruby-lang.org/en/3.4/Enumerable.html#method-i-group_by
    @days = executions.group_by { |execution| execution.performed_at.to_date }
  end

  private

  # BookingPolicy#timeline? decides
  def set_booking
    booking = @post.booking
    return @booking = booking if booking && policy(booking).timeline?

    render "posts/not_found", status: :not_found
  end
end
