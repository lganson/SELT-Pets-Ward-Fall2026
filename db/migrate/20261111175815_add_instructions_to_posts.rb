# frozen_string_literal: true

# Issue #24: free-text instructions for the sitter. Nullable so older posts still migrate.
# The check mirrors the model's 2,000 character limit (AGENTS.md rule 9); it passes when NULL.
class AddInstructionsToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :instructions, :text
    add_check_constraint :posts, "char_length(instructions) <= 2000",
                         name: "posts_instructions_max_length"
  end
end
