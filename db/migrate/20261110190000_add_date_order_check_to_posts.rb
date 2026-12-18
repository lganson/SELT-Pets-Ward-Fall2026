# frozen_string_literal: true

# Issue #19: backs the model's "end date must be on or after the start date" rule with a
# database check (AGENTS.md rule 9). A CHECK passes when either date is NULL, so older
# posts saved before dates existed are still allowed.
class AddDateOrderCheckToPosts < ActiveRecord::Migration[7.2]
  def change
    add_check_constraint :posts, "end_date >= start_date", name: "posts_end_date_not_before_start_date"
  end
end
