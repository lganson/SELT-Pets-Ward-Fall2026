# frozen_string_literal: true

class CreatePostCareTasks < ActiveRecord::Migration[7.2]
  def change
    create_table :post_care_tasks do |t|
      t.references :post, null: false, foreign_key: { on_delete: :cascade }
      t.references :care_task, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end

    add_index :post_care_tasks, [ :post_id, :care_task_id ], unique: true
  end
end
