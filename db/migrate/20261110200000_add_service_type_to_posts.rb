# frozen_string_literal: true

# Issue #22: a post is tagged with a service type. Nullable so older posts still migrate;
# the check mirrors Post::SERVICE_TYPES (AGENTS.md rule 9) and passes when it is NULL.
class AddServiceTypeToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :service_type, :string
    add_check_constraint :posts,
                         "service_type IN ('sitting', 'walking', 'feeding', 'grooming', 'boarding', 'other')",
                         name: "posts_service_type_in_list"
  end
end
