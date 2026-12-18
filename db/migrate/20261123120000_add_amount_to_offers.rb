# frozen_string_literal: true

# Issue #38: the sitter's price for the whole stay, stored in cents.
# Nullable because offers sent before #38 have no price; the model requires one on new offers.
# The check constraint backs the model validation (AGENTS.md rule 9).
class AddAmountToOffers < ActiveRecord::Migration[7.2]
  def change
    add_column :offers, :amount_cents, :integer
    add_check_constraint :offers, "amount_cents IS NULL OR amount_cents > 0", name: "offers_amount_positive"
  end
end
