# frozen_string_literal: true

# Issue #155: when an owner deletes a post, its pending offers stay as "withdrawn" with the
# post's title, so the sitter can see what happened. They no longer point at a post.
class KeepWithdrawnOffers < ActiveRecord::Migration[7.2]
  def up
    add_column :offers, :post_title, :string
    change_column_null :offers, :post_id, true

    remove_check_constraint :offers, name: "offers_status_in_list"
    add_check_constraint :offers, "status IN ('pending', 'accepted', 'declined', 'withdrawn')", name: "offers_status_in_list"
    # Only a withdrawn offer may lose its post, and it must keep the post's title (AGENTS.md rule 9).
    add_check_constraint :offers, "post_id IS NOT NULL OR status = 'withdrawn'", name: "offers_post_present_unless_withdrawn"
    add_check_constraint :offers, "status <> 'withdrawn' OR (post_title IS NOT NULL AND btrim(post_title) <> '')",
                         name: "offers_withdrawn_has_title"
  end

  def down
    execute "DELETE FROM offers WHERE status = 'withdrawn'"
    remove_check_constraint :offers, name: "offers_withdrawn_has_title"
    remove_check_constraint :offers, name: "offers_post_present_unless_withdrawn"
    remove_check_constraint :offers, name: "offers_status_in_list"
    add_check_constraint :offers, "status IN ('pending', 'accepted', 'declined')", name: "offers_status_in_list"
    change_column_null :offers, :post_id, false
    remove_column :offers, :post_title
  end
end
