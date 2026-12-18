# frozen_string_literal: true

# Issue #43: the owner's rating and review of the sitter on a settled booking.
# The unique index and check constraints back the model rules (AGENTS.md rule 9).
class CreateReviews < ActiveRecord::Migration[7.2]
  def change
    create_table :reviews do |t|
      t.references :booking, null: false, foreign_key: true, index: { unique: true }
      t.references :pet_owner_profile, null: false, foreign_key: true
      t.integer :rating, null: false
      t.text :body, null: false

      t.timestamps
    end
    add_check_constraint :reviews, "rating BETWEEN 1 AND 5", name: "reviews_rating_range"
    add_check_constraint :reviews, "char_length(body) <= 1000", name: "reviews_body_length"
  end
end
