# frozen_string_literal: true

# Issue #31: a post is booked when its owner accepts an offer. One booking per post, and an offer
# can only be the booking for its own post (unique indexes back the model checks, AGENTS.md rule 9).
class CreateBookings < ActiveRecord::Migration[7.2]
  def change
    create_table :bookings do |t|
      t.references :post, null: false, foreign_key: true, index: { unique: true }
      t.references :offer, null: false, foreign_key: true, index: { unique: true }

      t.timestamps
    end
  end
end
