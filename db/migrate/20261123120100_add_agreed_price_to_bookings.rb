# frozen_string_literal: true

# Issue #38: the price the owner and sitter agreed on, copied from the accepted offer, in cents.
# Nullable because bookings made before #38 have no agreed price.
class AddAgreedPriceToBookings < ActiveRecord::Migration[7.2]
  def change
    add_column :bookings, :agreed_price_cents, :integer
    add_check_constraint :bookings, "agreed_price_cents IS NULL OR agreed_price_cents > 0",
                         name: "bookings_agreed_price_positive"
  end
end
