# frozen_string_literal: true

# Issue #35: posts can now really be friends-only, so the database checks visibility too.
# The check mirrors Post::VISIBILITIES (AGENTS.md rule 9).
# https://api.rubyonrails.org/v7.2/classes/ActiveRecord/ConnectionAdapters/SchemaStatements.html#method-i-add_check_constraint
class AddVisibilityCheckToPosts < ActiveRecord::Migration[7.2]
  def change
    add_check_constraint :posts, "visibility IN ('private', 'friends_only', 'public')",
                         name: "posts_visibility_in_list"
  end
end
