# frozen_string_literal: true

class AddDaysOfWeekToCareTasks < ActiveRecord::Migration[7.2]
  def change
    add_column :care_tasks, :days_of_week, :string, array: true, default: []
  end
end
