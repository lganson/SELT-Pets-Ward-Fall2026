# frozen_string_literal: true

# Issue #41: who can read a booking's care timeline (what the sitter recorded, and when).
# Only the two people on the booking: the post's owner and the booked sitter.
class BookingPolicy
  attr_reader :account, :booking

  # Pundit passes the logged in account (pundit_user in ApplicationController) and the booking.
  def initialize(account, booking)
    @account = account
    @booking = booking
  end

  # TimelinesController#show. Booking#involves? is true for the owner and the booked sitter (issue #38).
  def timeline?
    account.present? && booking.present? && booking.involves?(account)
  end
end
