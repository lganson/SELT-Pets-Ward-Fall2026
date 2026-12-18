# frozen_string_literal: true

# Issue #36: Control who can comment on a post (everyone, friends_only, off).
# Keep in sync with Post::COMMENT_PERMISSIONS (AGENTS.md rule 9).
class AddCommentPermissionToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :comment_permission, :string, null: false, default: "everyone"
    add_check_constraint :posts,
                         "comment_permission IN ('everyone', 'friends_only', 'off')",
                         name: "posts_comment_permission_in_list"
  end
end
