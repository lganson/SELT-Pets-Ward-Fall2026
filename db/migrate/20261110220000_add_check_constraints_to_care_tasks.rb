# frozen_string_literal: true

# Issue #23: backs CareTask UI and model validations with PostgreSQL check constraints (AGENTS.md rule 9).
class AddCheckConstraintsToCareTasks < ActiveRecord::Migration[7.2]
  def change
    add_check_constraint :care_tasks, "times_per_day >= 1", name: "care_tasks_times_per_day_at_least_one"
    add_check_constraint :care_tasks, "duration IS NULL OR duration > 0", name: "care_tasks_duration_positive"
    add_check_constraint :care_tasks, "btrim(name) <> ''", name: "care_tasks_name_not_blank"
    add_check_constraint :care_tasks, "days_of_week <@ ARRAY['Mon','Tue','Wed','Thu','Fri','Sat','Sun']::varchar[]",
                         name: "care_tasks_days_of_week_valid"
  end
end
