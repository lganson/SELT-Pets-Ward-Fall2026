# frozen_string_literal: true

# Issue #40: the booked sitter's record of each care task they did, and when.
# The check constraint backs the model's note limit (AGENTS.md rule 9).
class CreateTaskExecutions < ActiveRecord::Migration[7.2]
  def change
    create_table :task_executions do |t|
      t.references :booking, null: false, foreign_key: true, index: false # the index below starts with booking_id
      t.references :care_task, null: false, foreign_key: true
      t.references :caretaker_profile, null: false, foreign_key: true
      t.datetime :performed_at, null: false
      t.text :note

      t.timestamps
    end
    # Counting a task's records for one day reads this index.
    add_index :task_executions, [ :booking_id, :care_task_id, :performed_at ],
              name: "index_task_executions_on_booking_task_and_time"
    add_check_constraint :task_executions, "note IS NULL OR char_length(note) <= 1000",
                         name: "task_executions_note_length"
  end
end
