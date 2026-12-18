# frozen_string_literal: true

# Issue #115: pet sitters view their aggregate schedule and care calendar across accepted bookings.
class SitterSchedulesController < ApplicationController
  before_action :require_login
  before_action :require_sitter_profile

  def show
    @schedule = SitterSchedule.new(current_account.caretaker_profile, month: params[:month])
  end

  private

  def require_sitter_profile
    return if current_account&.caretaker_profile.present?

    redirect_to account_path, alert: "Set up a sitter profile to view your schedule"
  end
end
