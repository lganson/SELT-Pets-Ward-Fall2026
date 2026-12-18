# frozen_string_literal: true

# Issue #40: the booked sitter marks a care task as done (POST /bookings/:booking_id/task_executions).
# The TaskExecution model checks the dates, the task and how many times it's been done today.
class TaskExecutionsController < ApplicationController
  before_action :require_login

  def create
    booking = Booking.includes(:post, :offer).find_by(id: params[:booking_id])
    sitter_profile = current_account.caretaker_profile
    # Only the booked sitter records care. Anyone else can't tell the booking exists.
    unless booking && sitter_profile && booking.offer.caretaker_profile_id == sitter_profile.id
      return render plain: "Booking not found", status: :not_found
    end

    execution = booking.task_executions.build(task_execution_params.merge(caretaker_profile: sitter_profile))
    if execution.save
      redirect_to post_path(booking.post), notice: execution.progress_text
    else
      redirect_to post_path(booking.post), alert: execution.errors.full_messages.to_sentence
    end
  end

  private

  # performed_at isn't permitted: the record always gets the time it was logged.
  def task_execution_params
    params.require(:task_execution).permit(:care_task_id, :note)
  end
end
