# frozen_string_literal: true

# Issue #42: when the owner settled the booking and the simulated payment's reference.
# Check constraints and the unique index back the model rules (AGENTS.md rule 9).
class AddSettlementToBookings < ActiveRecord::Migration[7.2]
  def change
    add_column :bookings, :settled_at, :datetime
    add_column :bookings, :payment_reference, :string
    add_index :bookings, :payment_reference, unique: true
    add_check_constraint :bookings, "(settled_at IS NULL) = (payment_reference IS NULL)",
                         name: "bookings_settled_with_reference"
  end
end
