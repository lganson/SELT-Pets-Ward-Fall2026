# frozen_string_literal: true

# Issue #37: an optional quoted price on a post, stored in cents, for the whole stay or per day.
# Check constraints back the model validations (AGENTS.md rule 9).
class AddQuotedPriceToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :quoted_price_cents, :integer
    add_column :posts, :price_unit, :string
    add_check_constraint :posts, "quoted_price_cents IS NULL OR quoted_price_cents > 0", name: "posts_quoted_price_positive"
    add_check_constraint :posts, "price_unit IS NULL OR price_unit IN ('total', 'per_day')", name: "posts_price_unit_in_list"
  end
end
