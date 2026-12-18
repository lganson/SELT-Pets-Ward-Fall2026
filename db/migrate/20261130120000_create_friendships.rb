# frozen_string_literal: true

# Issue #33: a friend request from one account (requester) to another (addressee).
# Pending until the addressee accepts it; an accepted row means the two are friends both ways.
# Check constraints and the unique index back the model validations (AGENTS.md rule 9).
# https://guides.rubyonrails.org/v7.2/active_record_migrations.html#creating-a-table
class CreateFriendships < ActiveRecord::Migration[7.2]
  def change
    create_table :friendships do |t|
      # to_table points both references at accounts:
      # https://api.rubyonrails.org/v7.2/classes/ActiveRecord/ConnectionAdapters/SchemaStatements.html#method-i-add_reference
      t.references :requester, null: false, foreign_key: { to_table: :accounts }
      t.references :addressee, null: false, foreign_key: { to_table: :accounts }
      t.string :status, null: false, default: "pending"

      t.timestamps
    end

    # One request per pair in either direction: LEAST/GREATEST puts (A, B) and (B, A) in the same order.
    # https://www.postgresql.org/docs/17/indexes-expressional.html
    add_index :friendships, "LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id)",
              unique: true, name: "index_friendships_on_pair"
    # https://api.rubyonrails.org/v7.2/classes/ActiveRecord/ConnectionAdapters/SchemaStatements.html#method-i-add_check_constraint
    add_check_constraint :friendships, "requester_id <> addressee_id", name: "friendships_not_self"
    add_check_constraint :friendships, "status IN ('pending', 'accepted')", name: "friendships_status_in_list"
  end
end
