# frozen_string_literal: true

# Issue #98: optional business name on a sitter (caretaker) profile.
class AddBusinessNameToCaretakerProfiles < ActiveRecord::Migration[7.2]
  def change
    add_column :caretaker_profiles, :business_name, :string, limit: 100
    add_check_constraint :caretaker_profiles, "char_length(business_name) <= 100",
                         name: "caretaker_profiles_business_name_max_length"
  end
end
