# frozen_string_literal: true

class CreateCareTasks < ActiveRecord::Migration[7.2]
  def change
    create_table :care_tasks do |t|
      t.references :pet, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.integer :times_per_day, null: false, default: 1
      t.integer :duration
      t.text :notes

      t.timestamps
    end

    add_index :care_tasks, [ :pet_id, :name ], unique: true
  end
end
