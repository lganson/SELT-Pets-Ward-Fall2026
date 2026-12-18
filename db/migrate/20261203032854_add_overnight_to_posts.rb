# frozen_string_literal: true

# Issue #39: allow pet owners to request overnight stays separately from daytime care tasks.
class AddOvernightToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :overnight, :boolean, default: false, null: false
    add_column :posts, :overnight_instructions, :text

    add_check_constraint :posts,
                         "NOT overnight OR (start_date IS NOT NULL AND end_date IS NOT NULL AND end_date > start_date)",
                         name: "posts_overnight_needs_at_least_one_night"
    add_check_constraint :posts,
                         "overnight_instructions IS NULL OR char_length(overnight_instructions) <= 2000",
                         name: "posts_overnight_instructions_max_length"
  end
end
