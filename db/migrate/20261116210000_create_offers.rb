# frozen_string_literal: true

# Issue #30: a sitter's offer to take a published post. One offer per sitter per post.
# Check constraints back the model validations (AGENTS.md rule 9).
class CreateOffers < ActiveRecord::Migration[7.2]
  def change
    create_table :offers do |t|
      t.references :post, null: false, foreign_key: true
      t.references :caretaker_profile, null: false, foreign_key: true
      t.text :message
      t.string :status, null: false, default: "pending"

      t.timestamps
    end

    add_index :offers, [ :post_id, :caretaker_profile_id ], unique: true
    add_check_constraint :offers, "status IN ('pending', 'accepted', 'declined')", name: "offers_status_in_list"
    add_check_constraint :offers, "char_length(message) <= 1000", name: "offers_message_max_length"
  end
end
