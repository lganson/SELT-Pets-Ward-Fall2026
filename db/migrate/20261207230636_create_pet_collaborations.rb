# frozen_string_literal: true

# Issue #49: an owner shares a pet with another account (the collaborator) so they can help manage it.
# Pending until the collaborator accepts; an accepted row makes them a co-manager of the pet.
# The check constraint and unique index back the model validations (AGENTS.md rule 9).
# https://guides.rubyonrails.org/v7.2/active_record_migrations.html#creating-a-table
class CreatePetCollaborations < ActiveRecord::Migration[7.2]
  def change
    create_table :pet_collaborations do |t|
      # Deleting the pet or the account deletes its shares too:
      # https://api.rubyonrails.org/v7.2/classes/ActiveRecord/ConnectionAdapters/SchemaStatements.html#method-i-add_foreign_key
      t.references :pet, null: false, foreign_key: { on_delete: :cascade }
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.string :status, null: false, default: "pending"

      t.timestamps
    end

    # One share per pet per account:
    # https://api.rubyonrails.org/v7.2/classes/ActiveRecord/ConnectionAdapters/SchemaStatements.html#method-i-add_index
    add_index :pet_collaborations, [ :pet_id, :account_id ], unique: true
    # https://api.rubyonrails.org/v7.2/classes/ActiveRecord/ConnectionAdapters/SchemaStatements.html#method-i-add_check_constraint
    add_check_constraint :pet_collaborations, "status IN ('pending', 'accepted')",
                         name: "pet_collaborations_status_in_list"
  end
end
