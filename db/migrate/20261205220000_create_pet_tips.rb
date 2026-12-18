# frozen_string_literal: true

# Issue #45: a pet tip a user shares, often started from a chatbot answer. Its own table, not a
# kind of post, so care-request rules (pets, dates, place, offers) don't apply to it.
class CreatePetTips < ActiveRecord::Migration[7.2]
  def change
    create_table :pet_tips do |t|
      t.references :account, null: false, foreign_key: true
      t.string :title, null: false
      t.text :body, null: false
      t.timestamps
    end

    # AGENTS.md rule 9: the same limits as PetTip's validations and the form's maxlength.
    add_check_constraint :pet_tips, "btrim(title) <> ''", name: "pet_tips_title_not_blank"
    add_check_constraint :pet_tips, "btrim(body) <> ''", name: "pet_tips_body_not_blank"
    add_check_constraint :pet_tips, "char_length(title) <= 150", name: "pet_tips_title_max_length"
    add_check_constraint :pet_tips, "char_length(body) <= 2000", name: "pet_tips_body_max_length"
  end
end
