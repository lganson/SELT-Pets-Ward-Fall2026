# frozen_string_literal: true

# A pet tip can carry the AI visuals (charts, breed photos, meal plans, ...) its author picked
# from the chat it came from. Stored as sanitized JSON (PetTipVisuals); always an array.
class AddVisualsToPetTips < ActiveRecord::Migration[7.2]
  def change
    add_column :pet_tips, :visuals, :jsonb, null: false, default: []
    add_check_constraint :pet_tips, "jsonb_typeof(visuals) = 'array'", name: "pet_tips_visuals_is_array"
    add_check_constraint :pet_tips, "jsonb_array_length(visuals) <= 4", name: "pet_tips_visuals_max_count"
  end
end
