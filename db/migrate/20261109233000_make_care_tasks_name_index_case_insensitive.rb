# frozen_string_literal: true

class MakeCareTasksNameIndexCaseInsensitive < ActiveRecord::Migration[7.2]
  def up
    remove_index :care_tasks, [ :pet_id, :name ], if_exists: true
    execute <<-SQL
      CREATE UNIQUE INDEX index_care_tasks_on_pet_id_and_lower_name
      ON care_tasks (pet_id, LOWER(name));
    SQL
  end

  def down
    execute "DROP INDEX IF EXISTS index_care_tasks_on_pet_id_and_lower_name;"
    add_index :care_tasks, [ :pet_id, :name ], unique: true, if_not_exists: true
  end
end
